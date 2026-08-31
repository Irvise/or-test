      SUBROUTINE LUSER01 (
     1     NEL    ,NUPARAM,NUVAR   ,NFUNC   ,IFUNC   ,NPF    ,
     2     TF     ,TIME   ,TIMESTEP,UPARAM  ,RHO     ,VOLUME ,
     3     EINT   ,NGL    ,SOUNDSP ,VISCMAX ,UVAR    ,OFF     ,
     4     SIGY   ,PLA    ,USERBUF)

      USE LAW_USERSO
      IMPLICIT NONE
      INTEGER NEL, NUPARAM, NUVAR, NGL(NEL), IDX
      INTEGER NPF(*), NFUNC, IFUNC(NFUNC)
      DOUBLE PRECISION
     .   TIME,TIMESTEP,UPARAM(NUPARAM),
     .   RHO(NEL), VOLUME(NEL), EINT(NEL), TEMP(NEL)
      DOUBLE PRECISION TF(*)
      DOUBLE PRECISION SOUNDSP(NEL),VISCMAX(NEL)
      TYPE(ULAWINTBUF) :: USERBUF
      DOUBLE PRECISION UVAR(NEL,NUVAR)
      DOUBLE PRECISION OFF(NEL),PLA(NEL), SIGY(NEL)
C     working arrays
      DOUBLE PRECISION
     .    SOUNDSP0, RHO0,
     .    EPS_BTS(6), EPS_ETS(6),
     .    SIG_BTS(6), SIG_ETS(6),
     .    STATEV_BTS(7), STATEV_ETS(7),
     .    T, ACC_EPS(6), FPREV0, ALONG, SQRT2
      INTEGER DEBUG, J
      LOGICAL FPSCHK
      interface
         subroutine mfront_luser01_wrapper(
     .         sig_ets, soundsp, statev_ets,
     .         eps_bts, eps_ets, sig_bts,
     .         statev_bts, props, rho, T, dt)
     .       bind(c,name='openradioss_luser01_interface')
         use, intrinsic :: iso_c_binding, only: c_double
         implicit none
         real(kind=c_double), dimension(6), intent(out) :: sig_ets
         real(kind=c_double), intent(inout) :: soundsp
         real(kind=c_double), dimension(7), intent(out) :: statev_ets
         real(kind=c_double), dimension(6), intent(in) :: eps_bts
         real(kind=c_double), dimension(6), intent(out) :: eps_ets
         real(kind=c_double), dimension(6), intent(in) :: sig_bts
         real(kind=c_double), dimension(7), intent(in) :: statev_bts
         real(kind=c_double), dimension(0), intent(in) :: props
         real(kind=c_double), intent(in), value :: rho
         real(kind=c_double), intent(in), value :: T
         real(kind=c_double), intent(in), value :: dt
         end subroutine mfront_luser01_wrapper
      end interface
      DEBUG  = 0
      SQRT2  = SQRT(2.0)
      FPSCHK = .TRUE.
      ALONG  = (2.05000000000000000D+05)*(1.d0-(2.99999999999999989D-01)
     &)/((1.d0+(2.99999999999999989D-01))*(1.d0-2.d0*(2.9999999999999998
     &9D-01)))
      DO IDX = 1,NEL
        SIG_BTS(1) = USERBUF%SIGOXX(IDX)
        SIG_BTS(2) = USERBUF%SIGOYY(IDX)
        SIG_BTS(3) = USERBUF%SIGOZZ(IDX)
        SIG_BTS(4) = USERBUF%SIGOXY(IDX)*SQRT2
        SIG_BTS(5) = USERBUF%SIGOZX(IDX)*SQRT2
        SIG_BTS(6) = USERBUF%SIGOYZ(IDX)*SQRT2
        RHO0       = USERBUF%RHO0(IDX)
        T          = USERBUF%TEMP(IDX)
        SOUNDSP0   = SOUNDSP(IDX)
        DO J = 1,7
          STATEV_BTS(J) = UVAR(IDX,J)
        END DO
        IF ((OFF(IDX).EQ.1).AND.(TIMESTEP.GT.0.D0)) THEN
          DO J = 1,6
            ACC_EPS(J) = UVAR(IDX,8 + J - 1)
            EPS_BTS(J) = ACC_EPS(J)
          END DO
          EPS_ETS(1) = ACC_EPS(1)+USERBUF%DEPSXX(IDX)
          EPS_ETS(2) = ACC_EPS(2)+USERBUF%DEPSYY(IDX)
          EPS_ETS(3) = ACC_EPS(3)+USERBUF%DEPSZZ(IDX)
          EPS_ETS(4) = ACC_EPS(4)+USERBUF%DEPSXY(IDX)/SQRT2
          EPS_ETS(5) = ACC_EPS(5)+USERBUF%DEPSZX(IDX)/SQRT2
          EPS_ETS(6) = ACC_EPS(6)+USERBUF%DEPSYZ(IDX)/SQRT2
          DO J = 1,6
            UVAR(IDX,8 + J - 1) = EPS_ETS(J)
          END DO
          CALL MFRONT_LUSER01_WRAPPER(SIG_ETS, SOUNDSP0,
     .       STATEV_ETS, EPS_BTS, EPS_ETS, SIG_BTS, STATEV_BTS,
     .       UPARAM, RHO0, T, TIMESTEP)
        ELSE
          DO J = 1,6
            EPS_ETS(J) = UVAR(IDX,8 + J - 1)
          END DO
          DO J = 1,6
            SIG_ETS(J) = SIG_BTS(J)
          END DO
          DO J = 1,7
            STATEV_ETS(J) = STATEV_BTS(J)
          END DO
        ENDIF
        USERBUF%SIGNXX(IDX) = SIG_ETS(1)
        USERBUF%SIGNYY(IDX) = SIG_ETS(2)
        USERBUF%SIGNZZ(IDX) = SIG_ETS(3)
        USERBUF%SIGNXY(IDX) = SIG_ETS(4)/SQRT2
        USERBUF%SIGNZX(IDX) = SIG_ETS(5)/SQRT2
        USERBUF%SIGNYZ(IDX) = SIG_ETS(6)/SQRT2
        IF (SOUNDSP0.GT.0) THEN
          SOUNDSP(IDX) = SOUNDSP0
        ELSE
          SOUNDSP(IDX) = SQRT(ALONG/RHO0)
        END IF
        VISCMAX(IDX) = 0.0
        DO J = 1,7
          UVAR(IDX,J) = STATEV_ETS(J)
        END DO
      IF (DEBUG.EQ.1) THEN
        PRINT *,'ELEMENT: ',IDX
        PRINT *,'  SIG_IN: ',SIG_BTS(1),SIG_BTS(2),
     .    SIG_BTS(3),SIG_BTS(4),SIG_BTS(5),SIG_BTS(6)
        PRINT *,'  G_IN(XX)=',EPS_BTS(1)
        PRINT *,'  G_IN(YY)=',EPS_BTS(2)
        PRINT *,'  G_IN(ZZ)=',EPS_BTS(3)
        PRINT *,'  G_IN(XY)=',EPS_BTS(4)
        PRINT *,'  G_IN(XZ)=',EPS_BTS(5)
        PRINT *,'  G_IN(YZ)=',EPS_BTS(6)
        PRINT *,'  G_OUT(XX)=',EPS_ETS(1)
        PRINT *,'  G_OUT(YY)=',EPS_ETS(2)
        PRINT *,'  G_OUT(ZZ)=',EPS_ETS(3)
        PRINT *,'  G_OUT(XY)=',EPS_ETS(4)
        PRINT *,'  G_OUT(XZ)=',EPS_ETS(5)
        PRINT *,'  G_OUT(YZ)=',EPS_ETS(6)
        PRINT *,'  SIG_OUT: ',SIG_ETS(1),SIG_ETS(2),
     .    SIG_ETS(3),SIG_ETS(4),SIG_ETS(5),SIG_ETS(6)
        PRINT *,'  SOUNDSP: ',SOUNDSP(IDX)
      ENDIF
      END DO
      RETURN
      END
