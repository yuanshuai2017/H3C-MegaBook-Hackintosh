DefinitionBlock ("", "SSDT", 2, "H3C", "LIDFIX", 0x00001000)
{
    External (BPNT, MethodObj)    // 0 Arguments
    External (LIDS, FieldUnitObj)
    External (PWRS, FieldUnitObj)
    External (SPNT, MethodObj)    // 0 Arguments
    External (_SB_.PC00.GFX0.CLID, UnknownObj)
    External (_SB_.PC00.LPCB.A_EC, DeviceObj)
    External (_SB_.PC00.LPCB.A_EC.ECAV, IntObj)
    External (_SB_.PC00.LPCB.A_EC.ECMT, MutexObj)
    External (_SB_.PC00.LPCB.A_EC.ECPS, FieldUnitObj)
    External (_SB_.PC00.LPCB.A_EC.LSTE, FieldUnitObj)
    External (_SB_.PC00.LPCB.A_EC.OSFG, FieldUnitObj)
    External (_SB_.PC00.LPCB.A_EC.XREG, MethodObj)    // 2 Arguments
    External (_SB_.PC00.LPCB.A_EC.LID0, DeviceObj)
    External (_SB_.PC00.LPCB.A_EC.LID0.XLID, MethodObj)    // 0 Arguments

    Scope (\_SB.PC00.LPCB.A_EC)
    {
        // Fix A_EC._REG: bypass ECRD(RefOf(LSTE/ECPS)) AE_AML_OPERAND_TYPE so OSFG=1 executes at boot.
        Method (_REG, 2, NotSerialized)
        {
            If (_OSI ("Darwin"))
            {
                If (((Arg0 == 0x03) && (Arg1 == One)))
                {
                    ECAV = One
                    Local0 = LSTE
                    If ((Local0 == Zero))
                    {
                        \_SB.PC00.GFX0.CLID = Zero
                    }
                    Else
                    {
                        \_SB.PC00.GFX0.CLID = 0x03
                    }

                    LIDS = Local0
                    OSFG = One
                    PWRS = (ECPS & One)
                    If (CondRefOf (\SPNT))
                    {
                        \SPNT ()
                    }

                    If (CondRefOf (\BPNT))
                    {
                        \BPNT ()
                    }
                }
            }
            Else
            {
                XREG (Arg0, Arg1)
            }
        }
    }

    Scope (\_SB.PC00.LPCB.A_EC.LID0)
    {
        Method (_LID, 0, Serialized)
        {
            If (_OSI ("Darwin"))
            {
                Local1 = One
                Local0 = Acquire (\_SB.PC00.LPCB.A_EC.ECMT, 0x03E8)
                If ((Local0 == Zero))
                {
                    Local1 = \_SB.PC00.LPCB.A_EC.LSTE
                    Release (\_SB.PC00.LPCB.A_EC.ECMT)
                }
                Else
                {
                    Local1 = \_SB.PC00.LPCB.A_EC.LSTE
                }

                If ((Local1 == One))
                {
                    \_SB.PC00.GFX0.CLID = 0x03
                    Return (One)
                }
                Else
                {
                    \_SB.PC00.GFX0.CLID = Zero
                    Return (Zero)
                }
            }
            Else
            {
                Return (XLID ())
            }
        }
    }
}
