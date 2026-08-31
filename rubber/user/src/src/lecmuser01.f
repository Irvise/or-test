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
      STIFINT = 0.D0
      WRITE(IOUT,*)' ** WARNING : no elastic material'
      WRITE(IOUT,*)'    property found to compute the'
      WRITE(IOUT,*)'    initial stiffness (STIFINT).'
      WRITE(IOUT,*)'    Define BulkModulus/ShearModulus'
      WRITE(IOUT,*)'    or YoungModulus/PoissonRatio for'
      WRITE(IOUT,*)'    a better initial time step.'
      RETURN
      END
