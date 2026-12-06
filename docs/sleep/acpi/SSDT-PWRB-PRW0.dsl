/*
 * SSDT-PWRB-PRW0 — Deep Idle wake via EC GPE 0x6E for H3C MegaBook 14 (LNL)
 *
 * Verified from native DSDT:
 *   - FADT Flags bit 4 = 1 (Control Method Power Button)
 *   - \_SB.PWRB (PNP0C0C) has neither _PRW nor PRW0
 *   - \_SB.PC00.LPCB.A_EC (PNP0C09) _GPE = 0x6E (110, inside GPE0)
 *   - A_EC._Q54 -> Notify(PWRB, 0x80); A_EC._Q0C/_Q0D -> Notify(LID0, 0x80)
 *
 * Injects _PRW (Darwin only) and Apple-specific PRW0 on \_SB.PWRB so
 * AppleACPIPlatform publishes acpi-wake-gpe = 110 and acpi-wake-s0-gpe = 110
 * and arms EC GPE 0x6E during Deep Idle halt.
 */
DefinitionBlock ("", "SSDT", 2, "S0IX", "PWRBPRW0", 0x00001000)
{
    External (_SB_.PWRB, DeviceObj)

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
}
