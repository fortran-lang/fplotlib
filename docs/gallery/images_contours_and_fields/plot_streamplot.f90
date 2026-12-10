! Streamplot
! ==========
!
! Streamlines of the field of a magnetic dipole. One field, seen many
! ways: density controls, colour and linewidth mapped to sampled fields,
! explicit seed points, multiple arrows, masked regions, and integration
! controls.

program plot_streamplot
    use, intrinsic :: ieee_arithmetic, only: ieee_is_finite, ieee_value, ieee_quiet_nan
    use fplotlib, only: add_circle, colorbar, dp, figure, savefig, scatter, &
                        set_aspect, subplot, streamplot, tight_layout, title, xlim, ylim
    implicit none

    integer, parameter :: n = 161
    real(dp), parameter :: w = 2.5_dp, r0 = 0.35_dp
    real(dp) :: x(n), y(n), u(n, n), v(n, n), s(n, n), cstr(n, n), byf(n, n), lwf(n, n)
    real(dp) :: seed_points(2, 10), nan_value, theta, r2, r5, lo_c, hi_c
    integer :: i, j

    nan_value = ieee_value(0.0_dp, ieee_quiet_nan)
    do i = 1, n
        x(i) = -w + 2.0_dp*w*real(i - 1, dp)/real(n - 1, dp)
        y(i) = x(i)
    end do
    do j = 1, n
        do i = 1, n
            r2 = x(i)**2 + y(j)**2
            if (r2 < r0*r0) then
                ! The field is singular at the dipole: mask the core, and
                ! fill the sampled scalars there with values the rim agrees
                ! with, since a lookup near the edge reads into the core.
                u(j, i) = nan_value
                v(j, i) = nan_value
                s(j, i) = nan_value
                byf(j, i) = 0.0_dp
            else
                r5 = r2*r2*sqrt(r2)
                u(j, i) = (2.0_dp*x(i)**2 - y(j)**2)/r5
                v(j, i) = 3.0_dp*x(i)*y(j)/r5
                s(j, i) = sqrt(u(j, i)**2 + v(j, i)**2)
                ! The vertical fraction of the field direction: bounded in
                ! [-1, 1], so a diverging map covers it evenly.
                byf(j, i) = v(j, i)/s(j, i)
            end if
        end do
    end do
    hi_c = maxval(s, mask=ieee_is_finite(s))
    lo_c = minval(s, mask=ieee_is_finite(s))
    do j = 1, n
        do i = 1, n
            if (ieee_is_finite(s(j, i))) then
                cstr(j, i) = log10(s(j, i))
            else
                cstr(j, i) = log10(hi_c)
            end if
            lwf(j, i) = 0.4_dp + 2.6_dp*(cstr(j, i) - log10(lo_c))/(log10(hi_c) - log10(lo_c))
        end do
    end do

    call figure(figsize=[10.0_dp, 12.0_dp])

! %%
! The plain field: closed loops through the poles, open lines out the
! sides, drawn at a density below the default.
    call subplot(4, 2, 1)
    call streamplot(x, y, u, v, density=0.7_dp, color="black")
    call title("Field Lines")

! %%
! A sampled scalar field can colour every segment. The strength spans
! three decades from the rim of the core outwards, so the colour carries
! its logarithm and the colorbar reads the same range.
    call subplot(4, 2, 2)
    call streamplot(x, y, u, v, color_field=cstr, lw=1.5_dp, cmap="inferno")
    call colorbar()
    call title("Field Strength")

! %%
! Colour and linewidth can map two different fields at once: the vertical
! fraction of the field direction sets the colour through a diverging
! map, the strength sets the width, and two arrows per line keep the
! direction readable without crowding it.
    call subplot(4, 2, 3)
    call streamplot(x, y, u, v, color_field=byf, lw_field=lwf, cmap="coolwarm", &
                    num_arrows=2, arrowsize=0.8_dp)
    call colorbar()
    call title("Strength and Direction")

! %%
! Manual seeds are supplied as (x, y) columns. A circle of seeds around
! the dipole picks out one loop per angle.
    do i = 1, 10
        theta = 2.0_dp*acos(-1.0_dp)*real(i - 1, dp)/10.0_dp
        seed_points(1, i) = 0.8_dp*cos(theta)
        seed_points(2, i) = 0.8_dp*sin(theta)
    end do
    call subplot(4, 2, 4)
    call streamplot(x, y, u, v, color="black", lw=1.2_dp, start_points=seed_points)
    call scatter(seed_points(1, :), seed_points(2, :), c="tab:blue", marker="o")
    call xlim(-w, w)
    call ylim(-w, w)
    call title("Seeding on a Circle")

! %%
! Several arrows along each line, at a density low enough that the
! spacing between lines shows.
    call subplot(4, 2, 5)
    call streamplot(x, y, u, v, density=0.5_dp, color="steelblue", &
                    num_arrows=4, arrowsize=0.9_dp)
    call title("Multiple Arrows")

! %%
! Density can be controlled independently in the x and y directions.
    call subplot(4, 2, 6)
    call streamplot(x, y, u, v, density_xy=[1.5_dp, 0.5_dp], color="black")
    call title("Uneven Density")

! %%
! A NaN in the field stops a line where the field is missing. The core
! is masked everywhere because the dipole is singular there; a second
! hole stands in for any region a real survey could not measure.
    do j = 1, n
        do i = 1, n
            r2 = (x(i) - 1.15_dp)**2 + (y(j) - 0.75_dp)**2
            if (r2 < 0.3_dp**2) then
                u(j, i) = nan_value
                v(j, i) = nan_value
            end if
        end do
    end do
    call subplot(4, 2, 7)
    call add_circle([0.0_dp, 0.0_dp], r0, facecolor="lightgray", edgecolor="none", alpha=0.6_dp)
    call add_circle([1.15_dp, 0.75_dp], 0.3_dp, facecolor="none", &
                    edgecolor="black", lw=1.0_dp)
    call streamplot(x, y, u, v, color="red", arrowsize=0.9_dp)
    call set_aspect(1.0_dp)
    call title("Masking the Singularity")

! %%
! Disabling broken lines lets new streamlines continue through occupied
! cells, which on closed loops weaves them into a dense braid.
    call subplot(4, 2, 8)
    call streamplot(x, y, u, v, density=0.6_dp, color="tab:blue", broken_streamlines=.false.)
    call title("Unbroken Field Lines")

    call tight_layout()
    call savefig("streamplot.png")

! %%
! The integration step and error scales trade speed for accuracy. Near
! a pole the loops bend sharply, which is exactly where a coarse step
! shows: the same seeds at three scales, drawn with no arrows at all.
    block
        integer, parameter :: ns = 25
        real(dp) :: seed_points(2, ns), scales(3)

        do i = 1, ns
            seed_points(1, i) = 1.9_dp
            seed_points(2, i) = -1.4_dp + 2.8_dp*real(i - 1, dp)/real(ns - 1, dp)
        end do

        scales = [0.05_dp, 1.0_dp, 5.0_dp]
        call figure(figsize=[12.0_dp, 4.5_dp])
        do i = 1, 3
            call subplot(1, 3, i)
            call streamplot(x, y, u, v, color="black", lw=0.8_dp, &
                            start_points=seed_points, &
                            integration_max_step_scale=scales(i), &
                            integration_max_error_scale=scales(i), &
                            broken_streamlines=.false., num_arrows=0)
            call add_circle([0.0_dp, 0.0_dp], r0, facecolor="white", &
                            edgecolor="black", lw=1.5_dp)
            call set_aspect(1.0_dp)
            call xlim(-0.5_dp, 2.4_dp)
            call ylim(-1.7_dp, 1.7_dp)
            call title("Integration scale = "//scale_text(scales(i)))
        end do
        call tight_layout()
        call savefig("streamplot_integration.png")
    end block

    print *, "wrote streamplot.png and streamplot_integration.png"

contains

    function scale_text(value) result(text)
        real(dp), intent(in) :: value
        character(len=16) :: text
        write (text, "(f5.2)") value
        text = adjustl(text)
    end function scale_text

end program plot_streamplot
