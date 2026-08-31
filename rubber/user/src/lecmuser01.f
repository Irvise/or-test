      SUBROUTINE LECMUSER01(IIN,IOUT,UPARAM,MAXUPARAM,NUPARAM, 
     .                NUVAR,IFUNC,MAXFUNC,NFUNC,STIFINT,
     .                USERBUF)
      USE LAW_USER
      IMPLICIT NONE
      INTEGER IIN,IOUT,MAXUPARAM,NUPARAM,NUVAR,
     .        MAXFUNC,NFUNC,IFUNC(MAXFUNC)
      DOUBLE PRECISION   UPARAM(MAXUPARAM),STIFINT
      TYPE(ULAWBUF) :: USERBUF
      NUPARAM = 0
      IF(NUPARAM.GT.MAXUPARAM)THEN
        WRITE(IOUT,*)' ** ERROR : NUPARAM GT MAXUPARAM'
        WRITE(IOUT,*)'      NUPARAM =',NUPARAM,
     .               ' MAXUPARAM =',MAXUPARAM
        RETURN
      ENDIF
C-------------------------------------------------
C     NUMBER OF USER ELEMENT VARIABLES AND CURVES
C-------------------------------------------------
      NUVAR = 9
C-------------------------------------------------
C     INITIAL STIFFNESS                           
C-------------------------------------------------
      STIFINT = (6.94444440000000043D+01)+4.d0*(2.77780000000000006D-02)
     &/3.d0
      RETURN
      END
