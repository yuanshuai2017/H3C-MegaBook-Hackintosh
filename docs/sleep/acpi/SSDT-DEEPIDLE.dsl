/*
 * SSDT-DEEPIDLE — S0ixStandby (H3C MegaBook 14 / Lunar Lake)
 *
 * Advertises Apple "Deep Idle" (S0 sleep, IOPMSystemSleepType 7) to
 * AppleACPIPlatform via \_SB.LPS0 and \_GPE.LXEN (Darwin only).
 */
DefinitionBlock ("", "SSDT", 2, "S0IX", "DEEPIDLE", 0x00001000)
{
    Scope (\_SB)
    {
        Method (LPS0, 0, NotSerialized)
        {
            If (_OSI ("Darwin"))
            {
                Debug = "S0IX: \\_SB.LPS0 evaluated"
                Return (One)
            }

            Return (Zero)
        }
    }

    Scope (\_GPE)
    {
        Method (LXEN, 0, NotSerialized)
        {
            If (_OSI ("Darwin"))
            {
                Debug = "S0IX: \\_GPE.LXEN evaluated"
                Return (One)
            }

            Return (Zero)
        }
    }
}
