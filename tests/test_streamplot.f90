program test_streamplot
    use fplotlib, only: colorbar, dp, figure, render_svg, streamplot
    use fplotlib_state, only: ax, cur_i
    implicit none

    integer, parameter :: n = 20
    real(dp) :: x(n), y(n), u(n, n), v(n, n), color_field(n, n), lw_field(n, n)
    real(dp) :: seeds(2, 3)
    character(len=:), allocatable :: svg
    real(dp) :: small_head, large_head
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

    u = 1.0_dp
    v = 0.0_dp
    seeds(:, 1) = [0.0_dp, 0.0_dp]
    call figure()
    call streamplot(x, y, u, v, start_points=seeds(:, 1:1), max_stream_points=8, num_arrows=0)
    if (ax(cur_i)%n_series /= 1) error stop "capped streamline missing"
    if (minval(ax(cur_i)%series(1)%x) >= 0.0_dp .or. maxval(ax(cur_i)%series(1)%x) <= 0.0_dp) &
        error stop "capped streamline must include both directions"
    if (ax(cur_i)%series(1)%n /= 15) error stop "capped streamline lost points at the join"

    call figure()
    call streamplot(x, y, u, v, density_xy=[0.05_dp, 1.0_dp], num_arrows=0)
    if (ax(cur_i)%n_series == 0) error stop "low x density drew no streamlines"
    call figure()
    call streamplot(x, y, u, v, density_xy=[1.0_dp, 0.01_dp], num_arrows=0)
    if (ax(cur_i)%n_series == 0) error stop "low y density drew no streamlines"
    call figure()
    call streamplot(x, y, u, v, density=0.01_dp, num_arrows=0)
    if (ax(cur_i)%n_series == 0) error stop "low scalar density drew no streamlines"

    block
        real(dp) :: shifted(1001), us(2, 1001), vs(2, 1001)
        do i = 1, size(shifted)
            shifted(i) = 1000.0_dp + 0.01_dp*real(i - 1, dp)
        end do
        us = 1.0_dp
        vs = 0.0_dp
        call figure()
        call streamplot(shifted, [-1.0_dp, 1.0_dp], us, vs, num_arrows=0)
        if (ax(cur_i)%n_series == 0) error stop "uniform shifted grid drew no streamlines"
        do i = 1, size(shifted)
            shifted(i) = 1.0e9_dp + 0.001_dp*real(i - 1, dp)
        end do
        call figure()
        call streamplot(shifted, [-1.0_dp, 1.0_dp], us, vs, num_arrows=0)
        if (ax(cur_i)%n_series == 0) error stop "uniform large-offset grid drew no streamlines"
    end block

    small_head = arrow_extent(1.0_dp)
    large_head = arrow_extent(2.0_dp)
    if (large_head <= 1.5_dp*small_head) error stop "arrowsize did not scale arrow geometry"
    call figure()
    call streamplot(x, y, u, v, start_points=seeds(:, 1:1), color="#bada55", arrowsize=0.0_dp)
    svg = render_svg()
    if (index(svg, 'fill="#bada55"') /= 0) error stop "zero arrowsize drew an arrowhead"
    lw_field = 3.0_dp
    call figure()
    call streamplot(x, y, u, v, start_points=seeds(:, 1:1), color="#bada55", lw_field=lw_field)
    svg = render_svg()
    i = index(svg, 'fill="#bada55"')
    if (i == 0) error stop "mapped-width arrowhead was not rendered"
    if (index(svg(i:), 'stroke="#bada55" stroke-width="3"') == 0) &
        error stop "arrow outline did not use the mapped linewidth"

contains

    function arrow_extent(size) result(extent)
        real(dp), intent(in) :: size
        real(dp) :: extent, px(3), py(3)
        character(len=:), allocatable :: output, path
        integer :: pos, first, last, k, ios

        call figure()
        call streamplot(x, y, u, v, start_points=seeds(:, 1:1), color="#bada55", lw=2.0_dp, arrowsize=size)
        output = render_svg()
        pos = index(output, 'fill="#bada55"')
        if (pos == 0) error stop "arrowhead was not rendered"
        first = index(output(:pos), '<path d="', back=.true.) + len('<path d="')
        last = index(output(first:), '"') + first - 2
        path = output(first:last)
        do k = 1, len(path)
            if (path(k:k) == "M" .or. path(k:k) == "L" .or. path(k:k) == "Z") path(k:k) = " "
        end do
        read (path, *, iostat=ios) px(1), py(1), px(2), py(2), px(3), py(3)
        if (ios /= 0) error stop "could not read arrowhead geometry"
        extent = maxval(px) - minval(px)
        if (index(output(pos:), 'stroke="#bada55" stroke-width="2"') == 0) &
            error stop "arrow outline did not retain the requested linewidth"
    end function arrow_extent
end program test_streamplot
