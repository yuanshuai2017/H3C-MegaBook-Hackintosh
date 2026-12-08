/*
 * SSDT-PWRB-PRW0 — Deep Idle wake via EC GPE 0x6E & single-press power-button sleep
 *                  for H3C MegaBook 14 (LNL)
 *
 * Verified from native DSDT:
 *   - FADT Flags bit 4 = 1 (Control Method Power Button)
 *   - \_SB.PWRB (PNP0C0C) has neither _PRW nor PRW0
 *   - \_SB.SLPB (PNP0C0E) is present (_STA = 0x0B) and matched by AppleACPIButton
 *   - \_SB.PC00.LPCB.A_EC (PNP0C09) _GPE = 0x6E (110, inside GPE0)
 *   - A_EC._Q54 -> Notify(PWRB, 0x80); macOS loginwindow ignores PWRB pulses < 0.35 s,
 *     whereas Notify(\_SB.SLPB, 0x80) sleeps immediately on a single short press.
 *
 * Requires OpenCore ACPI -> Patch:
 *   Rename A_EC._Q54 to XQ54 (Find: 14365f51353400, Replace: 14365851353400, Count: 1, DSDT)
 */
DefinitionBlock ("", "SSDT", 2, "S0IX", "PWRBPRW0", 0x00001000)
{
    External (_SB_.PWRB, DeviceObj)
    External (_SB_.SLPB, DeviceObj)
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

    Scope (\_SB.PC00.LPCB.A_EC)
    {
        Method (_Q54, 0, NotSerialized)
        {
            If (_OSI ("Darwin"))
            {
                If (CondRefOf (\_SB.SLPB))
                {
                    Notify (\_SB.SLPB, 0x80)
                }
                Else
                {
                    XQ54 ()
                }
            }
            Else
            {
                XQ54 ()
            }
        }
    }
}
