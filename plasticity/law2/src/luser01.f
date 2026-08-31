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
     .    EPS_BTS(6),
     .    EPS_ETS(6),
     .    SIG_BTS(6),
     .    SIG_ETS(6),
     .    STATEV_BTS(13),
     .    STATEV_ETS(13),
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
           real(kind = c_double), dimension(13), intent(out) ::
     . statev_ets
           real(kind = c_double), dimension(6), intent(in) :: eps_bts
           real(kind = c_double), dimension(6), intent(out) :: eps_ets
           real(kind = c_double), dimension(6), intent(in) :: sig_bts
           real(kind = c_double), dimension(13), intent(in) ::
     . statev_bts
           real(kind = c_double), dimension(2), intent(in) :: props
           real(kind = c_double), intent(in), value :: rho
           real(kind = c_double), intent(in), value :: T
           real(kind = c_double), intent(in), value :: dt
         end subroutine mfront_luser01_wrapper
      end interface
C-----------------------------------------------
C   LOOP OVER INTEGRATION POINTS
C-----------------------------------------------
      DEBUG  = 0
      SQRT2  = SQRT(2.0)
      FPSCHK = .TRUE.
C     Longitudinal elastic stiffness (lambda + 2 mu), giving the
C     elastic wave speed: c = SQRT(ALONG / rho0)
      ALONG  = UPARAM(1)*(1.d0-UPARAM(2))/((1.d0+UPARAM(2))*(1.d0-2.d0*U
     &PARAM(2)))
      DO IDX = 1,NEL
        SIG_BTS(1) =  USERBUF%SIGOXX(IDX)
        SIG_BTS(2) =  USERBUF%SIGOYY(IDX)
        SIG_BTS(3) =  USERBUF%SIGOZZ(IDX)
        SIG_BTS(4) =  USERBUF%SIGOXY(IDX)*SQRT2
        SIG_BTS(5) =  USERBUF%SIGOZX(IDX)*SQRT2
        SIG_BTS(6) =  USERBUF%SIGOYZ(IDX)*SQRT2
        RHO0       =  USERBUF%RHO0(IDX)
        T          =  USERBUF%TEMP(IDX)
        SOUNDSP0   =  SOUNDSP(IDX)
        STATEV_BTS(1) = UVAR(IDX, 1)
        STATEV_BTS(2) = UVAR(IDX, 2)
        STATEV_BTS(3) = UVAR(IDX, 3)
        STATEV_BTS(4) = UVAR(IDX, 4)
        STATEV_BTS(5) = UVAR(IDX, 5)
        STATEV_BTS(6) = UVAR(IDX, 6)
        STATEV_BTS(7) = UVAR(IDX, 7)
        STATEV_BTS(8) = UVAR(IDX, 8)
        STATEV_BTS(9) = UVAR(IDX, 9)
        STATEV_BTS(10) = UVAR(IDX, 10)
        STATEV_BTS(11) = UVAR(IDX, 11)
        STATEV_BTS(12) = UVAR(IDX, 12)
        STATEV_BTS(13) = UVAR(IDX, 13)
        IF ((OFF(IDX) .EQ. 1) .AND. (TIMESTEP .GT. 0.D0)) THEN
        ACC_EPS(1) = UVAR(IDX, 14)
        ACC_EPS(2) = UVAR(IDX, 15)
        ACC_EPS(3) = UVAR(IDX, 16)
        ACC_EPS(4) = UVAR(IDX, 17)
        ACC_EPS(5) = UVAR(IDX, 18)
        ACC_EPS(6) = UVAR(IDX, 19)
        EPS_BTS(1) = ACC_EPS(1)
        EPS_BTS(2) = ACC_EPS(2)
        EPS_BTS(3) = ACC_EPS(3)
        EPS_BTS(4) = ACC_EPS(4)
        EPS_BTS(5) = ACC_EPS(5)
        EPS_BTS(6) = ACC_EPS(6)
        EPS_ETS(1) = ACC_EPS(1) + USERBUF%DEPSXX(IDX)
        EPS_ETS(2) = ACC_EPS(2) + USERBUF%DEPSYY(IDX)
        EPS_ETS(3) = ACC_EPS(3) + USERBUF%DEPSZZ(IDX)
        EPS_ETS(4) = ACC_EPS(4) + USERBUF%DEPSXY(IDX)/SQRT2
        EPS_ETS(5) = ACC_EPS(5) + USERBUF%DEPSZX(IDX)/SQRT2
        EPS_ETS(6) = ACC_EPS(6) + USERBUF%DEPSYZ(IDX)/SQRT2
        UVAR(IDX, 14) = EPS_ETS(1)
        UVAR(IDX, 15) = EPS_ETS(2)
        UVAR(IDX, 16) = EPS_ETS(3)
        UVAR(IDX, 17) = EPS_ETS(4)
        UVAR(IDX, 18) = EPS_ETS(5)
        UVAR(IDX, 19) = EPS_ETS(6)
          CALL MFRONT_LUSER01_WRAPPER(SIG_ETS, SOUNDSP0,
     .       STATEV_ETS, EPS_BTS, EPS_ETS, SIG_BTS, STATEV_BTS,
     .       UPARAM, RHO0, T, TIMESTEP)
        ELSE
          DO J = 1,6
            EPS_ETS(J) = UVAR(IDX, 14 + J - 1)
          END DO
          DO J = 1,6
            SIG_ETS(J) = SIG_BTS(J)
          END DO
          DO J = 1,13
            STATEV_ETS(J) = STATEV_BTS(J)
          END DO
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
        UVAR(IDX, 1) = STATEV_ETS(1)
        UVAR(IDX, 2) = STATEV_ETS(2)
        UVAR(IDX, 3) = STATEV_ETS(3)
        UVAR(IDX, 4) = STATEV_ETS(4)
        UVAR(IDX, 5) = STATEV_ETS(5)
        UVAR(IDX, 6) = STATEV_ETS(6)
        UVAR(IDX, 7) = STATEV_ETS(7)
        UVAR(IDX, 8) = STATEV_ETS(8)
        UVAR(IDX, 9) = STATEV_ETS(9)
        UVAR(IDX, 10) = STATEV_ETS(10)
        UVAR(IDX, 11) = STATEV_ETS(11)
        UVAR(IDX, 12) = STATEV_ETS(12)
        UVAR(IDX, 13) = STATEV_ETS(13)
      IF (DEBUG .EQ. 1) THEN
         PRINT *,'DATA FOR ELEMENT: ',IDX
         PRINT *,'  STRESSES RECEIVED: ',SIG_BTS(1),
     .   SIG_BTS(2),SIG_BTS(3),SIG_BTS(4),
     .   SIG_BTS(5),SIG_BTS(6)
         PRINT *,'  F(XX)=',EPS_BTS(1)
         PRINT *,'  F(YY)=',EPS_BTS(2)
         PRINT *,'  F(ZZ)=',EPS_BTS(3)
         PRINT *,'  F(XY)=',EPS_BTS(4)
         PRINT *,'  F(XZ)=',EPS_BTS(5)
         PRINT *,'  F(YZ)=',EPS_BTS(6)
         PRINT *,'  F1(XX)=',EPS_ETS(1)
         PRINT *,'  F1(YY)=',EPS_ETS(2)
         PRINT *,'  F1(ZZ)=',EPS_ETS(3)
         PRINT *,'  F1(XY)=',EPS_ETS(4)
         PRINT *,'  F1(XZ)=',EPS_ETS(5)
         PRINT *,'  F1(YZ)=',EPS_ETS(6)
         PRINT *,'  STRESSES COMPUTED: ',SIG_ETS(1),
     .   SIG_ETS(2),SIG_ETS(3),SIG_ETS(4),
     .   SIG_ETS(5),SIG_ETS(6)
         PRINT *,'SPEED OF SOUND AFTER: ', SOUNDSP(IDX)
         PRINT *,' '
      ENDIF
      ENDDO
      RETURN
      END
