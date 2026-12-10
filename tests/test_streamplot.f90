program test_streamplot
    use fplotlib, only: colorbar, dp, figure, render_svg, streamplot
    implicit none

    integer, parameter :: n = 20
    real(dp) :: x(n), y(n), u(n, n), v(n, n), color_field(n, n), lw_field(n, n)
    real(dp) :: seeds(2, 3)
    character(len=:), allocatable :: svg
    integer :: i, j

    do i = 1, n
        x(i) = -1.0_dp + 2.0_dp*real(i - 1, dp)/real(n - 1, dp)
        y(i) = x(i)
    end do
    do j = 1, n
        do i = 1, n
            u(j, i) = 1.0_dp
            v(j, i) = 0.25_dp*x(i)
            color_field(j, i) = x(i) + y(j)
            lw_field(j, i) = 0.5_dp + 2.0_dp*(x(i) + 1.0_dp)/2.0_dp
        end do
    end do
    seeds(1, :) = -0.75_dp
    seeds(2, :) = [-0.5_dp, 0.0_dp, 0.5_dp]

    call figure(figsize=[6.0_dp, 4.0_dp])
    call streamplot(x, y, u, v, density_xy=[0.6_dp, 1.0_dp], color_field=color_field, &
                    lw_field=lw_field, cmap="autumn", start_points=seeds, num_arrows=2, &
                    broken_streamlines=.false., integration_max_step_scale=0.5_dp, &
                    integration_max_error_scale=0.75_dp)
    call colorbar()
    svg = render_svg()
    if (index(svg, "</svg>") == 0) error stop "streamplot did not render SVG"
    if (index(svg, "#ff") == 0) error stop "streamplot field colormap was not rendered"
    if (index(svg, "stroke-width") == 0) error stop "streamplot segments were not rendered"

    ! A tight point cap still draws, and honours the cap without error.
    call figure(figsize=[6.0_dp, 4.0_dp])
    call streamplot(x, y, u, v, max_stream_points=20)
    svg = render_svg()
    if (index(svg, "</svg>") == 0) error stop "capped streamplot did not render SVG"
    if (index(svg, "<path") == 0 .and. index(svg, "<line") == 0) &
        error stop "capped streamplot drew no lines"
end program test_streamplot
