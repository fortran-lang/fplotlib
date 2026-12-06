! Colormap reference
! ==================
!
! Reference for all 88 built-in colormaps in fplotlib, grouped into categories
! following matplotlib's
! `colormap reference <https://matplotlib.org/stable/gallery/color/colormap_reference.html>`_
! and Fabio Crameri's
! `Scientific Colour Maps <https://www.fabiocrameri.ch/colourmaps/>`_.
!
! Every colormap name is matched case-insensitively and also accepts a ``_r``
! suffix (for example ``"viridis_r"`` or ``"RdBu_r"``) to reverse its order.
! ``"grey"`` is accepted as an alias for ``"gray"``.

program plot_colormap_reference
    use fplotlib, only: axis, dp, figure, figtext, imshow, savefig, subplot, &
                        subplots_adjust, title
    implicit none

    integer, parameter :: ngrad = 256
    real(dp) :: gradient(2, ngrad)
    integer :: j

    do j = 1, ngrad
        gradient(:, j) = real(j - 1, dp)/real(ngrad - 1, dp)
    end do

! %%
! Perceptually Uniform Sequential
! -------------------------------
!
! Designed so equal steps in data correspond to equal perceived changes in
! lightness and color, and readable in grayscale and by viewers with color
! vision deficiency.

    call plot_color_gradients("Perceptually Uniform Sequential", [character(len=13) :: &
        "viridis", "plasma", "inferno", "magma", "cividis"])
    call savefig("cmap_perceptually_uniform.svg")

! %%
! Sequential
! ----------
!
! Single-hue and multi-hue lightness ramps suited for ordered data that
! progresses from low to high.

    call plot_color_gradients("Sequential", [character(len=13) :: &
        "Greys", "Purples", "Blues", "Greens", "Oranges", &
        "Reds", "YlOrRd", "GnBu", "BuPu", "YlGnBu"])
    call savefig("cmap_sequential.svg")

! %%
! Sequential (2)
! --------------
!
! Additional sequential ramps including grayscale, thermal, and classic
! matplotlib maps.

    call plot_color_gradients("Sequential (2)", [character(len=13) :: &
        "gray", "bone", "pink", "spring", "summer", "autumn", &
        "winter", "cool", "hot", "afmhot", "copper"])
    call savefig("cmap_sequential2.svg")

! %%
! Diverging
! ---------
!
! Two contrasting hues meeting at a neutral midpoint, suited for data with a
! meaningful center such as zero or a reference value.

    call plot_color_gradients("Diverging", [character(len=13) :: &
        "PiYG", "PRGn", "BrBG", "PuOr", "RdBu", "RdYlBu", &
        "RdYlGn", "Spectral", "coolwarm", "bwr", "seismic"])
    call savefig("cmap_diverging.svg")

! %%
! Cyclic and Qualitative
! ----------------------
!
! Cyclic maps wrap smoothly at the endpoints for periodic quantities such as
! phase or azimuth. Qualitative maps provide discrete colors for categorical
! data without interpolation between entries.

    call plot_color_gradients("Cyclic and Qualitative", [character(len=13) :: &
        "twilight", "hsv", "tab10", "tab20", "Set1"])
    call savefig("cmap_cyclic_qualitative.svg")

! %%
! Miscellaneous
! -------------
!
! Specialty maps for topography, bathymetry, and legacy rainbow palettes.

    call plot_color_gradients("Miscellaneous", [character(len=13) :: &
        "ocean", "gist_earth", "terrain", "gnuplot", "CMRmap", &
        "cubehelix", "rainbow", "jet", "turbo", "nipy_spectral"])
    call savefig("cmap_miscellaneous.svg")

! %%
! Scientific Colour Maps: Sequential
! ----------------------------------
!
! Perceptually uniform, color-vision-deficiency friendly sequential ramps from
! Fabio Crameri's Scientific Colour Maps.

    call plot_color_gradients("Scientific Colour Maps: Sequential", [character(len=13) :: &
        "batlow", "batlowW", "batlowK", "oslo", "lajolla", "bilbao", &
        "devon", "turku", "tokyo", "lapaz", "davos", "acton", &
        "nuuk", "hawaii", "imola", "buda", "bamako", "grayC"])
    call savefig("cmap_crameri_sequential.svg")

! %%
! Scientific Colour Maps: Diverging, Multi-sequential, and Cyclic
! ---------------------------------------------------------------
!
! Diverging, multi-sequential (``oleron``, ``fes``, ``bukavu``), and cyclic
! (``*O``) maps from Fabio Crameri's Scientific Colour Maps.

    call plot_color_gradients("Scientific Colour Maps: Diverging & Cyclic", &
        [character(len=13) :: &
        "vik", "roma", "berlin", "lisbon", "tofino", "bam", &
        "broc", "cork", "vanimo", "managua", "oleron", "fes", &
        "bukavu", "romaO", "brocO", "corkO", "vikO", "bamO"])
    call savefig("cmap_crameri_diverging_cyclic.svg")

contains

    subroutine plot_color_gradients(category, cmaps)
        character(len=*), intent(in) :: category
        character(len=*), intent(in) :: cmaps(:)
        integer :: i, nrows
        real(dp), parameter :: left = 0.22_dp, right = 0.98_dp, hsp = 0.15_dp
        real(dp) :: figh, ybot, ytop, cell, sep, yc

        nrows = size(cmaps)
        figh = 0.40_dp + 0.15_dp + (real(nrows, dp) + real(nrows - 1, dp)*hsp)*0.24_dp
        ybot = 0.15_dp/figh
        ytop = 1.0_dp - 0.40_dp/figh
        cell = (ytop - ybot)/(real(nrows, dp) + hsp*real(nrows - 1, dp))
        sep = hsp*cell

        call figure(figsize=[6.4_dp, figh])
        call subplots_adjust(left=left, right=right, bottom=ybot, top=ytop, hspace=hsp)

        do i = 1, nrows
            call subplot(nrows, 1, i)
            call imshow(gradient, aspect="auto", cmap=trim(cmaps(i)))
            call axis("off")
            if (i == 1) call title(category, fontsize=13.0_dp)
            yc = ytop - (real(i - 1, dp)*(cell + sep) + 0.5_dp*cell)
            call figtext(left - 0.015_dp, yc, trim(cmaps(i)), fontsize=10.0_dp, &
                         ha="right", va="center")
        end do
    end subroutine plot_color_gradients

end program plot_colormap_reference
