/*
 * SSDT-PWRB-PRW0 — Deep Idle wake via EC GPE 0x6E & single-press power-button sleep
 *                  (with post-wake debounce) for H3C MegaBook 14 (LNL)
 *
 * Verified from native DSDT:
 *   - FADT Flags bit 4 = 1 (Control Method Power Button)
 *   - \_SB.PWRB (PNP0C0C) has neither _PRW nor PRW0
 *   - \_SB.SLPB (PNP0C0E) is present (_STA = 0x0B) and matched by AppleACPIButton
 *   - \_SB.PC00.LPCB.A_EC (PNP0C09) _GPE = 0x6E (110, inside GPE0)
 *   - A_EC._Q54 -> Notify(PWRB, 0x80); macOS loginwindow ignores PWRB pulses < 0.35 s,
 *     whereas Notify(\_SB.SLPB, 0x80) sleeps immediately on a single short press.
 *   - Waking via Power Button also queues EC query _Q54 right at resume; hooking
 *     \_SB.PC00.LPCB.NTIR (called unconditionally by PEPD._DSM fn 5/6 on S0ix
 *     entry/exit) suppresses _Q54 -> SLPB during sleep and for 3.0 s after wake.
 *
 * Requires OpenCore ACPI -> Patch (both Count: 1, TableSignature: DSDT):
 *   1. Rename A_EC._Q54 to XQ54 (Find: 14365f51353400, Replace: 14365851353400)
 *   2. Rename LPCB.NTIR to XNTR (Find: 142d4e54495209, Replace: 142d584e545209)
 */
DefinitionBlock ("", "SSDT", 2, "S0IX", "PWRBPRW0", 0x00001001)
{
    External (_SB_.PWRB, DeviceObj)
    External (_SB_.SLPB, DeviceObj)
    External (_SB_.PC00.LPCB, DeviceObj)
    External (_SB_.PC00.LPCB.XNTR, MethodObj)    // 1 Arguments
    External (_SB_.PC00.LPCB.A_EC, DeviceObj)
    External (_SB_.PC00.LPCB.A_EC.XQ54, MethodObj)    // 0 Arguments

    Scope (\_SB.PWRB)
    {
        Method (_PRW, 0, NotSerialized)  // _PRW: Power Resources for Wake
        {
            If (_OSI ("Darwin"))
            {
                Return (Package (0x02)
                {
                    0x6E,
                    0x03
                })
            }

            Return (Package (0x02)
            {
                0x6E,
                Zero
            })
        }

        Name (PRW0, Package (0x02)
        {
            0x6E,
            0x03
        })
    }

    Scope (\_SB.PC00.LPCB)
    {
        Name (SLPF, Zero)    // 1 while inside S0ix deep standby (PEPD._DSM fn 5..fn 6)
        Name (WKT0, Zero)    // ACPI Timer (100 ns units) at last S0ix exit

        Method (NTIR, 1, Serialized)
        {
            If (_OSI ("Darwin"))
            {
                If ((Arg0 == One))
                {
                    SLPF = One
                }
                ElseIf ((Arg0 == Zero))
                {
                    SLPF = Zero
                    WKT0 = Timer
                }
            }

            If (CondRefOf (\_SB.PC00.LPCB.XNTR))
            {
                XNTR (Arg0)
            }
        }
    }

    Scope (\_SB.PC00.LPCB.A_EC)
    {
        Name (PBT0, Zero)    // ACPI Timer (100 ns units) at last accepted SLPB sleep pulse

        Method (_Q54, 0, NotSerialized)
        {
            If (_OSI ("Darwin"))
            {
                Local0 = Timer
                Local1 = Zero

                // Suppress power-button wake query from immediately re-sleeping:
                //   1) while inside S0ix (SLPF == 1),
                //   2) within 3.0 s (30,000,000 * 100 ns = 0x01C9C380) after S0ix exit,
                //   3) within 2.0 s (20,000,000 * 100 ns = 0x01312D00) of last SLPB pulse.
                If ((\_SB.PC00.LPCB.SLPF == One))
                {
                    Local1 = One
                }
                ElseIf (((\_SB.PC00.LPCB.WKT0 != Zero) && (Local0 >= \_SB.PC00.LPCB.WKT0)))
                {
                    If (((Local0 - \_SB.PC00.LPCB.WKT0) < 0x01C9C380))
                    {
                        Local1 = One
                    }
                }

                If (((Local1 == Zero) && (PBT0 != Zero) && (Local0 >= PBT0)))
                {
                    If (((Local0 - PBT0) < 0x01312D00))
                    {
                        Local1 = One
                    }
                }

                If ((Local1 == Zero))
                {
                    If (CondRefOf (\_SB.SLPB))
                    {
                        PBT0 = Local0
                        Notify (\_SB.SLPB, 0x80)
                    }
                    Else
                    {
                        XQ54 ()
                    }
                }
            }
            Else
            {
                XQ54 ()
            }
        }
    }
}
