! Streamplot
! ==========
!
! Streamplots display the direction and shape of a two-dimensional vector
! field. This example demonstrates density controls, colour and linewidth
! mapped to data, explicit seed points, multiple arrows, masked regions, and
! integration controls.

program plot_streamplot
    use, intrinsic :: ieee_arithmetic, only: ieee_value, ieee_quiet_nan
    use fplotlib, only: add_circle, add_rectangle, axis, colorbar, dp, figure, imshow, &
                        savefig, scatter, set_aspect, subplot, streamplot, tight_layout, &
                        title, xlim, ylim
    implicit none

    integer, parameter :: n = 100
    real(dp), parameter :: w = 3.0_dp
    real(dp) :: x(n), y(n), u(n, n), v(n, n), speed(n, n), lw_field(n, n)
    real(dp) :: u_masked(n, n), v_masked(n, n), mask_view(n, n)
    real(dp) :: seed_points(2, 6), nan_value
    integer :: i, j

    do i = 1, n
        x(i) = -w + 2.0_dp*w*real(i - 1, dp)/real(n - 1, dp)
        y(i) = x(i)
    end do
    do j = 1, n
        do i = 1, n
            u(j, i) = -1.0_dp - x(i)**2 + y(j)
            v(j, i) = 1.0_dp + x(i) - y(j)**2
            speed(j, i) = sqrt(u(j, i)**2 + v(j, i)**2)
        end do
    end do
    lw_field = 5.0_dp*speed/maxval(speed)

    call figure(figsize=[10.0_dp, 12.0_dp])

! %%
! Density can be controlled independently in the x and y directions.
    call subplot(4, 2, 1)
    call streamplot(x, y, u, v, density_xy=[0.5_dp, 1.0_dp])
    call title("Varying Density")

! %%
! A sampled scalar field can colour every segment; colorbar uses the same range.
    call subplot(4, 2, 2)
    call streamplot(x, y, u, v, color_field=u, lw=2.0_dp, cmap="autumn")
    call colorbar()
    call title("Varying Color")

! %%
! Linewidth varies with speed while arrows remain evenly distributed.
    call subplot(4, 2, 3)
    call streamplot(x, y, u, v, density=0.6_dp, color="black", &
                    lw_field=lw_field, num_arrows=5)
    call title("Varying Line Width")

! %%
! Manual seeds are supplied as (x, y) columns, each inside the vector grid.
    seed_points(1, :) = [-2.0_dp, -1.0_dp, 0.0_dp, 1.0_dp, 2.0_dp, -1.0_dp]
    seed_points(2, :) = [-2.0_dp, -1.0_dp, 0.0_dp, 1.0_dp, 2.0_dp, 2.0_dp]
    call subplot(4, 2, 4)
    call streamplot(x, y, u, v, color_field=u, lw=2.0_dp, cmap="autumn", &
                    start_points=seed_points)
    call scatter(seed_points(1, :), seed_points(2, :), c="blue", marker="o")
    call colorbar()
    call xlim(-w, w)
    call ylim(-w, w)
    call title("Controlling Starting Points")

! %%
! Multiple arrows can be placed on each streamline.
    call subplot(4, 2, 5)
    call streamplot(x, y, u, v, num_arrows=3)
    call title("Multiple Arrows")

! %%
! Leave the corresponding empty cell open, as in the Matplotlib example.
    call subplot(4, 2, 6)
    call axis("off")

! %%
! A masked patch and NaNs both stop streamlines at missing parts of the field.
    nan_value = ieee_value(0.0_dp, ieee_quiet_nan)
    u_masked = u
    v_masked = v
    u_masked(40:60, 40:60) = nan_value
    v_masked(40:60, 40:60) = nan_value
    u_masked(1:20, 1:20) = nan_value
    v_masked(1:20, 1:20) = nan_value
    mask_view = 1.0_dp
    mask_view(40:60, 40:60) = 0.0_dp
    call subplot(4, 2, 7)
    call imshow(mask_view, cmap="gray", extent=[-w, w, -w, w], origin="lower", aspect="auto")
    call add_rectangle([-0.61_dp, -0.61_dp], 1.22_dp, 1.22_dp, &
                       facecolor="lightgray", edgecolor="none", alpha=0.5_dp)
    call streamplot(x, y, u_masked, v_masked, color="red")
    call set_aspect(1.0_dp)
    call title("Streamplot with Masking")

! %%
! Disabling broken lines lets new streamlines continue through occupied cells.
    call subplot(4, 2, 8)
    call streamplot(x, y, u, v, broken_streamlines=.false.)
    call title("Unbroken Streamlines")

    call tight_layout()
    call savefig("streamplot.png")

! %%
! The integration step and error scales trade speed for accuracy. A lifting
! cylinder provides a curved flow in which the differences are visible.
    block
        integer, parameter :: nf = 50, ns = 50
        real(dp) :: xf(nf), yf(nf), vx(nf, nf), vy(nf, nf), seed_points(2, ns)
        real(dp) :: theta, radius, vr, vt, scales(3)

        do i = 1, nf
            xf(i) = -2.0_dp + 4.0_dp*real(i - 1, dp)/real(nf - 1, dp)
            yf(i) = -3.0_dp + 6.0_dp*real(i - 1, dp)/real(nf - 1, dp)
        end do
        do j = 1, nf
            do i = 1, nf
                theta = atan2(yf(j), xf(i))
                radius = sqrt(xf(i)**2 + yf(j)**2)
                vr = -cos(theta)/radius**2
                vt = -sin(theta)/radius**2 - 1.0_dp/radius
                vx(j, i) = vr*cos(theta) - vt*sin(theta) + 1.0_dp
                vy(j, i) = vr*sin(theta) + vt*cos(theta)
            end do
        end do
        do i = 1, ns
            seed_points(1, i) = -1.75_dp
            seed_points(2, i) = -2.0_dp + 4.0_dp*real(i - 1, dp)/real(ns - 1, dp)
        end do

        scales = [0.05_dp, 1.0_dp, 5.0_dp]
        call figure(figsize=[12.0_dp, 4.5_dp])
        do i = 1, 3
            call subplot(1, 3, i)
            call streamplot(xf, yf, vx, vy, color="black", lw=0.8_dp, &
                            start_points=seed_points, &
                            integration_max_step_scale=scales(i), &
                            integration_max_error_scale=scales(i), &
                            broken_streamlines=.false., num_arrows=0)
            call add_circle([0.0_dp, 0.0_dp], 1.0_dp, facecolor="white", &
                            edgecolor="black", lw=1.5_dp)
            call set_aspect(1.0_dp)
            call xlim(-2.0_dp, 2.0_dp)
            call ylim(-1.5_dp, 1.5_dp)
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
