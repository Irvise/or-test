      SUBROUTINE LECMUSER01(IIN,IOUT,UPARAM,MAXUPARAM,NUPARAM, 
     .                NUVAR,IFUNC,MAXFUNC,NFUNC,STIFINT,
     .                USERBUF)
      USE LAW_USER
      IMPLICIT NONE
      INTEGER IIN,IOUT,MAXUPARAM,NUPARAM,NUVAR,J,
     .        MAXFUNC,NFUNC,IFUNC(MAXFUNC)
      DOUBLE PRECISION   UPARAM(MAXUPARAM),STIFINT
      TYPE(ULAWBUF) :: USERBUF
      NUPARAM = 2
      IF(NUPARAM.GT.MAXUPARAM)THEN
        WRITE(IOUT,*)' ** ERROR : NUPARAM GT MAXUPARAM'
        WRITE(IOUT,*)'      NUPARAM =',NUPARAM,
     .               ' MAXUPARAM =',MAXUPARAM
        RETURN
      ENDIF
C
C-----------------------------------------------
C     INPUT FILE READING (USER DATA)
C-----------------------------------------------

      READ(IIN,*) (UPARAM(J), J = 1, NUPARAM)
C-------------------------------------------------
C     NUMBER OF USER ELEMENT VARIABLES AND CURVES
C-------------------------------------------------
      NUVAR = 19
C-------------------------------------------------
C     INITIAL STIFFNESS                           
C-------------------------------------------------
      STIFINT = UPARAM(1)*(1.d0-UPARAM(2))/((1.d0+UPARAM(2))*(1.d0-2.d0*
     &UPARAM(2)))
      RETURN
      END
