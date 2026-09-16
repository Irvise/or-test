#!/usr/bin/env python3
"""instrument.py — patch the generated luser01.f with a per-call dump.

Dumps, for element 1 of every law call: NCYCLE, TIMESTEP, USERBUF R11..R33,
DEPS (6), engine EPS=ES (6), strain rate EPSP (6), old stress SIGO (6),
the wrapper's accumulated strain ACC_EPS (6) and the returned stress
SIG_ETS (6). One list-directed record per call into frame_dump.dat.
"""
import re
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "src/luser01.f"
src = open(path).read()

if "FRAME_DUMP" in src:
    print("already instrumented")
    sys.exit(0)

# declarations, inserted in the declaration section
anchor = "      LOGICAL TEMPCHK"
assert anchor in src
src = src.replace(anchor, anchor + """
      INTEGER :: FRAME_DUMP_INIT = 0
      DOUBLE PRECISION :: FDV(48)""", 1)

# dump before accumulation (inside the OFF==1 branch, after ACC_EPS read)
pre = """          IF (IDX.EQ.1) THEN
            FDV(1) = USERBUF%R11(IDX)
            FDV(2) = USERBUF%R12(IDX)
            FDV(3) = USERBUF%R13(IDX)
            FDV(4) = USERBUF%R21(IDX)
            FDV(5) = USERBUF%R22(IDX)
            FDV(6) = USERBUF%R23(IDX)
            FDV(7) = USERBUF%R31(IDX)
            FDV(8) = USERBUF%R32(IDX)
            FDV(9) = USERBUF%R33(IDX)
            FDV(10) = USERBUF%DEPSXX(IDX)
            FDV(11) = USERBUF%DEPSYY(IDX)
            FDV(12) = USERBUF%DEPSZZ(IDX)
            FDV(13) = USERBUF%DEPSXY(IDX)
            FDV(14) = USERBUF%DEPSYZ(IDX)
            FDV(15) = USERBUF%DEPSZX(IDX)
            FDV(16) = USERBUF%EPSXX(IDX)
            FDV(17) = USERBUF%EPSYY(IDX)
            FDV(18) = USERBUF%EPSZZ(IDX)
            FDV(19) = USERBUF%EPSXY(IDX)
            FDV(20) = USERBUF%EPSYZ(IDX)
            FDV(21) = USERBUF%EPSZX(IDX)
            FDV(22) = USERBUF%EPSPXX(IDX)
            FDV(23) = USERBUF%EPSPYY(IDX)
            FDV(24) = USERBUF%EPSPZZ(IDX)
            FDV(25) = USERBUF%EPSPXY(IDX)
            FDV(26) = USERBUF%EPSPYZ(IDX)
            FDV(27) = USERBUF%EPSPZX(IDX)
            FDV(28) = USERBUF%SIGOXX(IDX)
            FDV(29) = USERBUF%SIGOYY(IDX)
            FDV(30) = USERBUF%SIGOZZ(IDX)
            FDV(31) = USERBUF%SIGOXY(IDX)
            FDV(32) = USERBUF%SIGOYZ(IDX)
            FDV(33) = USERBUF%SIGOZX(IDX)
            FDV(34) = ACC_EPS(1)
            FDV(35) = ACC_EPS(2)
            FDV(36) = ACC_EPS(3)
            FDV(37) = ACC_EPS(4)
            FDV(38) = ACC_EPS(5)
            FDV(39) = ACC_EPS(6)
          END IF
"""
anchor = "          DO J = 1,6\n            EPS_BTS(J) = ACC_EPS(J)\n          END DO"
assert anchor in src
src = src.replace(anchor, anchor + "\n" + pre, 1)

# dump after the wrapper call: returned stress (SIG_ETS) + EPS_ETS
post = """          IF (IDX.EQ.1) THEN
            FDV(40) = SIG_ETS(1)
            FDV(41) = SIG_ETS(2)
            FDV(42) = SIG_ETS(3)
            FDV(43) = SIG_ETS(4)
            FDV(44) = SIG_ETS(5)
            FDV(45) = SIG_ETS(6)
            FDV(46) = EPS_ETS(1)
            FDV(47) = EPS_ETS(4)
            FDV(48) = EPS_ETS(5)
            WRITE(77,'(1X,I8,1X,E12.5,48(1X,E14.7))')
     .        USERBUF%NCYCLE,TIMESTEP,
     .        (FDV(J),J=1,48)
          END IF
"""
anchor = """     .       UPARAM, RHO0, T, TIMESTEP)"""
assert anchor in src
src = src.replace(anchor, anchor + "\n" + post, 1)

# open the dump file once
anchor = "      ALONG  = MAX(UPARAM(1),UPARAM(2),UPARAM(3))"
assert anchor in src
src = src.replace(anchor, """      IF (FRAME_DUMP_INIT.EQ.0) THEN
        FRAME_DUMP_INIT = 1
        OPEN(77, FILE='frame_dump.dat', STATUS='UNKNOWN',
     .    POSITION='APPEND', FORM='FORMATTED')
      END IF
""" + anchor, 1)

open(path, "w").write(src)
print("instrumented:", path)