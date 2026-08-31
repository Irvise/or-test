      SUBROUTINE LUSER01 (
     1     NEL    ,NUPARAM,NUVAR   ,NFUNC   ,IFUNC   ,NPF    ,
     2     TF     ,TIME   ,TIMESTEP,UPARAM  ,RHO     ,VOLUME , 
     3     EINT   ,NGL    ,SOUNDSP ,VISCMAX ,UVAR    ,OFF     , 
     4     SIGY   ,PLA    ,USERBUF) 

      USE LAW_USERSO 
      IMPLICIT NONE
C-----------------------------------------------
C    INPUT DATA
C-----------------------------------------------
      INTEGER NEL, NUPARAM, NUVAR, NGL(NEL), IDX
      INTEGER NPF(*), NFUNC, IFUNC(NFUNC)
      DOUBLE PRECISION
     .   TIME,TIMESTEP,UPARAM(NUPARAM),
     .   RHO(NEL), VOLUME(NEL), EINT(NEL), TEMP(NEL)
      DOUBLE PRECISION TF(*)
C-----------------------------------------------
C   OUTPUT VARIABLES
C-----------------------------------------------
      DOUBLE PRECISION SOUNDSP(NEL),VISCMAX(NEL)
C-----------------------------------------------
C   INPUT-OUTPUT VARIABLES
C-----------------------------------------------
      TYPE(ULAWINTBUF) :: USERBUF
      DOUBLE PRECISION UVAR(NEL,NUVAR)
      DOUBLE PRECISION OFF(NEL),PLA(NEL), SIGY(NEL)
C-----------------------------------------------
C   TEMPORARY VARIABLES
C-----------------------------------------------
      DOUBLE PRECISION
     .    SOUNDSP0,
     .    RHO0,
     .    EPS_BTS(9),
     .    EPS_ETS(9),
     .    SIG_BTS(6),
     .    SIG_ETS(6),
     .    STATEV_BTS(1),
     .    STATEV_ETS(1),
     .    T,
     .    ACC_EPS(6),
     .    FPREV0,
     .    ALONG,
     .    SQRT2
      INTEGER DEBUG
      INTEGER J
      LOGICAL FPSCHK
C-----------------------------------------------
C   C-interface
C-----------------------------------------------
      interface
         subroutine mfront_luser01_wrapper(
     .                 sig_ets, soundsp, statev_ets,
     .                 eps_bts, eps_ets, sig_bts,
     .                 statev_bts, props, rho, T, dt)
     .         bind(c,name = 'openradioss_luser01_interface')
           use, intrinsic :: iso_c_binding, only: c_int,
     .                                            c_double
           implicit none
           real(kind = c_double), dimension(6), intent(out) :: sig_ets
           real(kind = c_double), intent(inout) :: soundsp
           real(kind = c_double), dimension(1), intent(out) ::
     . statev_ets
           real(kind = c_double), dimension(9), intent(in) :: eps_bts
           real(kind = c_double), dimension(9), intent(out) :: eps_ets
           real(kind = c_double), dimension(6), intent(in) :: sig_bts
           real(kind = c_double), dimension(1), intent(in) ::
     . statev_bts
           real(kind = c_double), dimension(0), intent(in) :: props
           real(kind = c_double), intent(in), value :: rho
           real(kind = c_double), intent(in), value :: T
           real(kind = c_double), intent(in), value :: dt
         end subroutine mfront_luser01_wrapper
      end interface
C-----------------------------------------------
C   LOOP OVER INTEGRATION POINTS
C-----------------------------------------------
      DEBUG  = 1
      SQRT2  = SQRT(2.0)
      FPSCHK = .TRUE.
C     Longitudinal elastic stiffness (lambda + 2 mu), giving the
C     elastic wave speed: c = SQRT(ALONG / rho0)
      ALONG  = (6.94444440000000043D+01)+4.d0*(2.77780000000000006D-02)/
     &3.d0
      DO IDX = 1,NEL
        SIG_BTS(1) =  USERBUF%SIGOXX(IDX)
        SIG_BTS(2) =  USERBUF%SIGOYY(IDX)
        SIG_BTS(3) =  USERBUF%SIGOZZ(IDX)
        SIG_BTS(4) =  USERBUF%SIGOXY(IDX)*SQRT2
        SIG_BTS(5) =  USERBUF%SIGOZX(IDX)*SQRT2
        SIG_BTS(6) =  USERBUF%SIGOYZ(IDX)*SQRT2
        FPREV0 = 0.D0
        DO J = 1,9
          EPS_BTS(J) = UVAR(IDX, 1 + J - 1)
          FPREV0 = FPREV0 + ABS(EPS_BTS(J))
        END DO
        IF (FPREV0 .EQ. 0.D0) THEN
          EPS_BTS(1) = 1.D0
          EPS_BTS(2) = 1.D0
          EPS_BTS(3) = 1.D0
          EPS_BTS(4) = 0.D0
          EPS_BTS(5) = 0.D0
          EPS_BTS(6) = 0.D0
          EPS_BTS(7) = 0.D0
          EPS_BTS(8) = 0.D0
          EPS_BTS(9) = 0.D0
        END IF
        EPS_ETS(1) = USERBUF%FPSXX(IDX)
        EPS_ETS(2) = USERBUF%FPSYY(IDX)
        EPS_ETS(3) = USERBUF%FPSZZ(IDX)
        EPS_ETS(4) = USERBUF%FPSXY(IDX)
        EPS_ETS(5) = USERBUF%FPSYX(IDX)
        EPS_ETS(6) = USERBUF%FPSXZ(IDX)
        EPS_ETS(7) = USERBUF%FPSZX(IDX)
        EPS_ETS(8) = USERBUF%FPSYZ(IDX)
        EPS_ETS(9) = USERBUF%FPSZY(IDX)
        IF (FPSCHK .AND. USERBUF%NCYCLE .GT. 0) THEN
          IF ((ABS(EPS_ETS(1))+ABS(EPS_ETS(2))+ABS(EPS_ETS(3))
     .        +ABS(EPS_ETS(4))+ABS(EPS_ETS(5))+ABS(EPS_ETS(6))
     .        +ABS(EPS_ETS(7))+ABS(EPS_ETS(8))+ABS(EPS_ETS(9)))
     .        .LT. 1.E-12) THEN
            PRINT *,'** MFront/OpenRadioss error: the'
            PRINT *,'   deformation gradient (FPS) is empty.'
            PRINT *,'   The total strain element formulation'
            PRINT *,'   is required (Ismstr=10).' 
            CALL ARRET(2)
          END IF
          FPSCHK = .FALSE.
        END IF
        DO J = 1,9
          UVAR(IDX, 1 + J - 1) = EPS_ETS(J)
        END DO
        RHO0       =  USERBUF%RHO0(IDX)
        T          =  USERBUF%TEMP(IDX)
        SOUNDSP0   =  SOUNDSP(IDX)
        IF (OFF(IDX) .EQ. 1) THEN
          CALL MFRONT_LUSER01_WRAPPER(SIG_ETS, SOUNDSP0,
     .       STATEV_ETS, EPS_BTS, EPS_ETS, SIG_BTS, STATEV_BTS,
     .       UPARAM, RHO0, T, TIMESTEP)
        ENDIF
        USERBUF%SIGNXX(IDX) = SIG_ETS(1)
        USERBUF%SIGNYY(IDX) = SIG_ETS(2)
        USERBUF%SIGNZZ(IDX) = SIG_ETS(3)
        USERBUF%SIGNXY(IDX) = SIG_ETS(4)/SQRT2
        USERBUF%SIGNZX(IDX) = SIG_ETS(5)/SQRT2
        USERBUF%SIGNYZ(IDX) = SIG_ETS(6)/SQRT2
        IF (SOUNDSP0 .GT. 0) THEN
          SOUNDSP(IDX) = SOUNDSP0
        ELSE
          SOUNDSP(IDX) = SQRT(ALONG/RHO0)
        END IF
        VISCMAX(IDX) = 0.0
      IF (DEBUG .EQ. 1) THEN
         PRINT *,'DATA FOR ELEMENT: ',IDX
         PRINT *,'  STRESSES RECEIVED: ',SIG_BTS(1),
     .   SIG_BTS(2),SIG_BTS(3),SIG_BTS(4),
     .   SIG_BTS(5),SIG_BTS(6)
         PRINT *,'  F(11)=',EPS_BTS(1)
         PRINT *,'  F(22)=',EPS_BTS(2)
         PRINT *,'  F(33)=',EPS_BTS(3)
         PRINT *,'  F(12)=',EPS_BTS(4)
         PRINT *,'  F(21)=',EPS_BTS(5)
         PRINT *,'  F(13)=',EPS_BTS(6)
         PRINT *,'  F(31)=',EPS_BTS(7)
         PRINT *,'  F(23)=',EPS_BTS(8)
         PRINT *,'  F(32)=',EPS_BTS(9)
         PRINT *,'  F1(11)=',EPS_ETS(1)
         PRINT *,'  F1(22)=',EPS_ETS(2)
         PRINT *,'  F1(33)=',EPS_ETS(3)
         PRINT *,'  F1(12)=',EPS_ETS(4)
         PRINT *,'  F1(21)=',EPS_ETS(5)
         PRINT *,'  F1(13)=',EPS_ETS(6)
         PRINT *,'  F1(31)=',EPS_ETS(7)
         PRINT *,'  F1(23)=',EPS_ETS(8)
         PRINT *,'  F1(32)=',EPS_ETS(9)
         PRINT *,'  STRESSES COMPUTED: ',SIG_ETS(1),
     .   SIG_ETS(2),SIG_ETS(3),SIG_ETS(4),
     .   SIG_ETS(5),SIG_ETS(6)
         PRINT *,'SPEED OF SOUND AFTER: ', SOUNDSP(IDX)
         PRINT *,' '
      ENDIF
      ENDDO
      RETURN
      END
