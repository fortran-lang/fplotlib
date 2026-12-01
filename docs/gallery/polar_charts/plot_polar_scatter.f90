! Scatter plot on polar axis
! ==========================
!
! Size increases radially in this example and colour increases with angle
! (just to verify the symbols are being scattered correctly). It mirrors
! matplotlib's `Scatter plot on polar axis
! <https://matplotlib.org/stable/gallery/pie_and_polar_charts/polar_scatter.html>`_
! gallery chart, all three of its pictures.

program plot_polar_scatter
    use fplotlib, only: clf, dp, figure, savefig, scatter, set_polar, &
                        set_rorigin, set_theta_offset, set_thetagrids, &
                        set_thetalimits
    implicit none

    integer, parameter :: n = 150
    real(dp), parameter :: pi = 3.141592653589793_dp
    real(dp) :: theta(n), r(n), area(n)
    real(dp) :: seed
    integer :: i

! %%
! Fix the seed of the small generator below, as the fixed seed numpy draws
! makes the matplotlib example reproducible, then draw the sample: radii
! and angles uniform in the disc of radius 2, the area of each point from
! its radius squared, which is how matplotlib's ``s`` reads an area, and
! the colour of each point its own angle.

    seed = 19680801.0_dp
    do i = 1, n
        r(i) = 2.0_dp*rnd(seed)
        theta(i) = 2.0_dp*pi*rnd(seed)
        area(i) = 200.0_dp*r(i)**2
    end do

! %%
! Scatter plot on polar axis
! --------------------------
!
! The whole circle: every point its own area and its own colour on the hsv
! colormap, three quarters opaque.

    call figure(figsize=[6.4_dp, 4.8_dp])
    call set_polar()
    call scatter(theta, r, cvals=theta, sizes=area, cmap="hsv", alpha=0.75_dp)

    call savefig("polar_scatter.svg")

! %%
! Scatter plot on polar axis, with offset origin
! ----------------------------------------------
!
! The main difference with the previous plot is the configuration of the
! origin radius, producing an annulus. Additionally, the theta zero
! location is set to rotate the plot. Matplotlib asks for
! ``set_theta_zero_location('W', offset=10)``, which is one offset in
! radians: West is pi, and its offset is applied from there, in degrees.

    call clf()
    call set_polar()
    call scatter(theta, r, cvals=theta, sizes=area, cmap="hsv", alpha=0.75_dp)
    call set_rorigin(-2.5_dp)
    call set_theta_offset(pi + 10.0_dp*pi/180.0_dp)

    call savefig("polar_scatter_offset.svg")

! %%
! Scatter plot on polar axis confined to a sector
! -----------------------------------------------
!
! The main difference with the previous plots is the configuration of the
! theta start and end limits, producing a sector instead of a full circle.
! Matplotlib asks for ``set_thetamin(45)`` and ``set_thetamax(135)`` in
! degrees; fplotlib's set_thetalimits takes radians. The angular grid goes
! in steps of 15 degrees rather than the default 45, by set_thetagrids,
! which matplotlib's set_thetagrids takes in degrees too.

    call clf()
    call set_polar()
    call scatter(theta, r, cvals=theta, sizes=area, cmap="hsv", alpha=0.75_dp)
    call set_thetalimits(pi/4.0_dp, 3.0_dp*pi/4.0_dp)
    call set_thetagrids([(15.0_dp*real(i, dp), i=0, 23)])

    call savefig("polar_scatter_sector.svg")

    print *, "wrote polar_scatter.svg, polar_scatter_offset.svg", &
             " and polar_scatter_sector.svg"

! %%
! A small deterministic generator
! -----------------------------------------------
! the fractional part of a largesine, the way the test suite draws its stand-in random numbers.
contains

    function rnd(s) result(u)
        real(dp), intent(inout) :: s
        real(dp) :: u

        s = sin(s*12.9898_dp)*43758.5453_dp
        u = s - floor(s)
    end function rnd

end program plot_polar_scatter
