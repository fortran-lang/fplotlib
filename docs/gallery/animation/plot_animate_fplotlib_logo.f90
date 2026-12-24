! fplotlib logo, saved as an animated GIF
! =======================================
!
! The fplotlib logo rebuilt from primitives: filled disks, rings, spokes and
! sector markers, plus an orthographic projection of a sampled height field.
! Each frame advances the phase of the height field, and
! :f:subr:`save_animation` encodes the frames into a looping GIF.

program logo_animation
    use fplotlib
    implicit none
    integer, parameter :: n = 30, nc = 360, n_frames = 32
    real(dp), parameter :: pi = acos(-1.0_dp)
    character(*), parameter :: gold = "#f8a63e", orange = "#e88629"
    character(*), parameter :: blue = "#28608f", navy = "#173b60"
    character(*), parameter :: purple = "#734f96"
    character(*), parameter :: cream = "#fff0cd"
    real(dp) :: x(0:n,0:n), y(0:n,0:n), a, r, amplitude, phase
    real(dp) :: xx(4), yy(4), cx(0:nc), cy(0:nc)
    integer :: i, j, k, s, frame

    call figure(figsize=[8.0_dp, 8.0_dp], dpi=80.0_dp)
    do frame = 0, n_frames - 1
        call clf()
        phase = 2.0_dp*pi*real(frame,dp)/real(n_frames,dp)
        amplitude = cos(phase)
        call subplots_adjust(left=0.0_dp, right=1.0_dp, bottom=0.0_dp, top=1.0_dp)
        call xlim(-1.04_dp, 1.04_dp)
        call ylim(-1.04_dp, 1.04_dp)
        call axis("off")

        ! Each artist gets an explicit layer, independent of fplotlib defaults.
        call disk(1.000_dp, purple, 1.0_dp)
        call disk(0.963_dp, blue, 2.0_dp)
        call disk(0.923_dp, cream, 3.0_dp)
        call disk(0.905_dp, navy, 4.0_dp)
        call disk(0.820_dp, cream, 5.0_dp)
        call disk(0.802_dp, purple, 6.0_dp)

        ! Rings, spokes, and small calibration marks.
        do k = 1, 7
            r = 0.802_dp * real(k, dp) / 7.0_dp
            call ring(r, cream, 1.3_dp, 7.0_dp)
        end do
        do k = 0, 23
            a = 2.0_dp*pi*real(k, dp)/24.0_dp
            call line([0.0_dp, 0.802_dp*cos(a)], [0.0_dp, 0.802_dp*sin(a)], cream, 1.3_dp, 7.0_dp)
        end do
        call ring(0.887_dp, gold, 1.5_dp, 7.0_dp)
        call ring(0.838_dp, cream, 2.5_dp, 7.0_dp)
        do k = 0, 11
            a = 2.0_dp*pi*real(k, dp)/12.0_dp
            call line([0.837_dp*cos(a), 0.908_dp*cos(a)], &
                      [0.837_dp*sin(a), 0.908_dp*sin(a)], cream, 3.0_dp, 8.0_dp)
            a = a + pi/12.0_dp
            call line([0.866_dp*cos(a), 0.908_dp*cos(a)], &
                      [0.866_dp*sin(a), 0.908_dp*sin(a)], gold, 1.4_dp, 8.0_dp)
        end do
        do k = 0, 3
            a = pi*real(k, dp)/2.0_dp
            call sector(a-0.18_dp, a+0.18_dp, 0.852_dp, 0.905_dp, orange)
            call line([0.835_dp*cos(a), 0.915_dp*cos(a)], &
                      [0.835_dp*sin(a), 0.915_dp*sin(a)], cream, 3.0_dp, 10.0_dp)
        end do

        ! Orthographic projection of a sampled height field. Draw cells from
        ! back to front so nearer filled cells hide the mesh behind them.
        do j = 0, n
            do i = 0, n
                call project(-1.0_dp + 2.0_dp*real(i,dp)/n, &
                             -1.0_dp + 2.0_dp*real(j,dp)/n, x(i,j), y(i,j))
            end do
        end do
        do s = 2*n-2, 0, -1
            do i = max(0,s-(n-1)), min(n-1,s)
                j = s-i
                xx = [x(i,j), x(i+1,j), x(i+1,j+1), x(i,j+1)]
                yy = [y(i,j), y(i+1,j), y(i+1,j+1), y(i,j+1)]
                call add_polygon(xx, yy, facecolor=cream, edgecolor=blue, lw=0.8_dp)
                call set_zorder(11.0_dp)
            end do
        end do
        call add_frame(transparent=.true.)
    end do
    call save_animation("logo.gif", fps=12.5_dp, loop=.true.)
    print *, "Wrote logo.gif"

contains

    subroutine disk(radius, color, layer)
        real(dp), intent(in) :: radius, layer
        character(*), intent(in) :: color
        integer :: m
        do m = 0, nc
            a = 2.0_dp*pi*real(m,dp)/nc
            cx(m) = radius*cos(a)
            cy(m) = radius*sin(a)
        end do
        call add_polygon(cx, cy, facecolor=color, edgecolor=color, lw=0.0_dp)
        call set_zorder(layer)
    end subroutine disk

    subroutine ring(radius, color, width, layer)
        real(dp), intent(in) :: radius, width, layer
        character(*), intent(in) :: color
        integer :: m
        do m = 0, nc
            a = 2.0_dp*pi*real(m,dp)/nc
            cx(m) = radius*cos(a)
            cy(m) = radius*sin(a)
        end do
        call line(cx, cy, color, width, layer)
    end subroutine ring

    subroutine line(px, py, color, width, layer)
        real(dp), intent(in) :: px(:), py(:), width, layer
        character(*), intent(in) :: color
        call plot(px, py, color=color, lw=width)
        call set_zorder(layer)
    end subroutine line

    subroutine sector(a0, a1, inner, outer, color)
        real(dp), intent(in) :: a0, a1, inner, outer
        character(*), intent(in) :: color
        real(dp) :: px(42), py(42), angle
        integer :: m
        do m = 0, 20
            angle = a0 + (a1-a0)*real(m,dp)/20.0_dp
            px(m+1) = outer*cos(angle)
            py(m+1) = outer*sin(angle)
            px(42-m) = inner*cos(angle)
            py(42-m) = inner*sin(angle)
        end do
        call add_polygon(px, py, facecolor=color, edgecolor=color, lw=0.0_dp)
        call set_zorder(9.0_dp)
    end subroutine sector

    subroutine project(u, v, px, py)
        real(dp), intent(in) :: u, v
        real(dp), intent(out) :: px, py
        real(dp) :: z
        z = 1.30_dp*exp(-6.0_dp*((u-0.04_dp)**2 + (v-0.68_dp)**2)) &
          + 0.95_dp*exp(-7.0_dp*((u+0.10_dp)**2 + (v+0.50_dp)**2)) &
          - 0.55_dp*exp(-6.0_dp*((u-0.65_dp)**2 + v**2)) &
          - 0.55_dp*exp(-6.0_dp*((u+0.62_dp)**2 + v**2))
        px = 0.37_dp*(u-v)
        py = 0.19_dp*(u+v) + 0.25_dp*amplitude*z - 0.08_dp
    end subroutine project
end program logo_animation