! Tests for the public image loader. The small PNG writer here uses stored
! deflate blocks by default, so the tests need no Python or binary fixtures.
module test_load_image
    use fplotlib, only: dp, load_image
    use fplotlib_io, only: write_bytes
    use fplotlib_png, only: png_encode, zlib_compress
    use fplotlib_status, only: status_t
    use, intrinsic :: iso_fortran_env, only: int64
    use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
    implicit none
    private

    public :: load_image_check

    type :: byte_buf_t
        integer, allocatable :: b(:)
        integer :: n = 0
    end type byte_buf_t

contains

    subroutine load_image_check()
        integer :: rgba(4, 8, 8)
        integer :: raw_rgb(14), raw_gray(8), raw_gray_trns(3)
        integer :: raw_gray_alpha(5), raw_palette(2), raw_rgb16(13)
        integer :: gray(3, 2)
        character(len=:), allocatable :: encoded, compressed_text
        integer, allocatable :: raw_run(:), compressed(:)
        real(dp), allocatable :: image(:, :, :)
        type(status_t) :: status
        integer :: x, y, xx, yy, r, g, b, a

        call execute_command_line("mkdir -p tests/out")

        ! A round trip through fplotlib's own encoder also exercises its row
        ! filters and fixed-Huffman deflate stream.
        do y = 1, 8
            do x = 1, 8
                xx = x - 1
                yy = y - 1
                rgba(:, x, y) = [mod(17 + 31*xx + 13*yy, 256), &
                                 mod(3 + 7*xx + 29*yy, 256), &
                                 mod(201 + 11*xx + 5*yy, 256), &
                                 mod(23 + 19*xx + 7*yy, 256)]
            end do
        end do
        encoded = png_encode(8, 8, rgba)
        call write_bytes("tests/out/load_image_roundtrip.png", encoded, status)
        call require_ok(status, "writing round-trip PNG")
        call load_image("tests/out/load_image_roundtrip.png", image, status)
        call require_ok(status, "loading round-trip PNG")
        call expect_shape(image, 8, 8, 4, "round-trip PNG")
        do y = 1, 8
            do x = 1, 8
                call expect_pixel(image, y, x, real(rgba(:, x, y), dp)/255.0_dp, &
                                  "round-trip PNG")
            end do
        end do

        ! Stored blocks and two IDAT chunks, with RGB pixels.
        raw_rgb = [0, 255, 0, 0, 0, 255, 0, &
                   0, 0, 0, 255, 255, 255, 255]
        call make_png("tests/out/load_image_rgb.png", 2, 2, 8, 2, raw_rgb, &
                      split_idat=.true.)
        call load_image("tests/out/load_image_rgb.png", image, status)
        call require_ok(status, "loading stored RGB PNG")
        call expect_shape(image, 2, 2, 3, "stored RGB PNG")
        call expect_pixel(image, 1, 1, [1.0_dp, 0.0_dp, 0.0_dp], "RGB red")
        call expect_pixel(image, 1, 2, [0.0_dp, 1.0_dp, 0.0_dp], "RGB green")
        call expect_pixel(image, 2, 1, [0.0_dp, 0.0_dp, 1.0_dp], "RGB blue")
        call expect_pixel(image, 2, 2, [1.0_dp, 1.0_dp, 1.0_dp], "RGB white")

        ! A long run makes the fixed-Huffman encoder emit a match whose
        ! distance is exactly the number of bytes already produced.
        allocate (raw_run(301))
        raw_run = 0
        compressed_text = zlib_compress(raw_run)
        allocate (compressed(len(compressed_text)))
        do x = 1, len(compressed_text)
            compressed(x) = iachar(compressed_text(x:x))
        end do
        call make_png("tests/out/load_image_match.png", 300, 1, 8, 0, raw_run, &
                      zstream=compressed)
        call load_image("tests/out/load_image_match.png", image, status)
        call require_ok(status, "loading fixed-Huffman match PNG")
        call expect_shape(image, 1, 300, 3, "fixed-Huffman match PNG")
        if (any(image /= 0.0_dp)) error stop "load_image: wrong fixed-Huffman match output"

        ! Grayscale is expanded to RGB, and tRNS adds an alpha channel.
        gray = reshape([0, 64, 128, 192, 255, 32], [3, 2])
        raw_gray = [0, 0, 64, 128, 0, 192, 255, 32]
        call make_png("tests/out/load_image_gray.png", 3, 2, 8, 0, raw_gray)
        call load_image("tests/out/load_image_gray.png", image, status)
        call require_ok(status, "loading grayscale PNG")
        call expect_shape(image, 2, 3, 3, "grayscale PNG")
        do y = 1, 2
            do x = 1, 3
                call expect_pixel(image, y, x, &
                                  [real(gray(x, y), dp)/255.0_dp, &
                                   real(gray(x, y), dp)/255.0_dp, &
                                   real(gray(x, y), dp)/255.0_dp], "grayscale PNG")
            end do
        end do

        raw_gray_trns = [0, 64, 128]
        call make_png("tests/out/load_image_gray_trns.png", 2, 1, 8, 0, &
                      raw_gray_trns, trns=[0, 64])
        call load_image("tests/out/load_image_gray_trns.png", image, status)
        call require_ok(status, "loading transparent grayscale PNG")
        call expect_shape(image, 1, 2, 4, "transparent grayscale PNG")
        call expect_pixel(image, 1, 1, [64.0_dp/255.0_dp, 64.0_dp/255.0_dp, &
                                       64.0_dp/255.0_dp, 0.0_dp], "gray tRNS")
        call expect_pixel(image, 1, 2, [128.0_dp/255.0_dp, 128.0_dp/255.0_dp, &
                                       128.0_dp/255.0_dp, 1.0_dp], "gray tRNS")

        raw_gray_alpha = [0, 64, 128, 255, 0]
        call make_png("tests/out/load_image_gray_alpha.png", 2, 1, 8, 4, raw_gray_alpha)
        call load_image("tests/out/load_image_gray_alpha.png", image, status)
        call require_ok(status, "loading grayscale-alpha PNG")
        call expect_shape(image, 1, 2, 4, "grayscale-alpha PNG")
        call expect_pixel(image, 1, 1, [64.0_dp/255.0_dp, 64.0_dp/255.0_dp, &
                                       64.0_dp/255.0_dp, 128.0_dp/255.0_dp], "gray alpha")
        call expect_pixel(image, 1, 2, [1.0_dp, 1.0_dp, 1.0_dp, 0.0_dp], "gray alpha")

        ! Two-bit palette indices, including a partial transparency entry.
        raw_palette = [0, 27]
        call make_png("tests/out/load_image_palette.png", 4, 1, 2, 3, raw_palette, &
                      palette=[255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255], &
                      trns=[255, 128, 0])
        call load_image("tests/out/load_image_palette.png", image, status)
        call require_ok(status, "loading palette PNG")
        call expect_shape(image, 1, 4, 4, "palette PNG")
        call expect_pixel(image, 1, 1, [1.0_dp, 0.0_dp, 0.0_dp, 1.0_dp], "palette 0")
        call expect_pixel(image, 1, 2, [0.0_dp, 1.0_dp, 0.0_dp, 128.0_dp/255.0_dp], "palette 1")
        call expect_pixel(image, 1, 3, [0.0_dp, 0.0_dp, 1.0_dp, 0.0_dp], "palette 2")
        call expect_pixel(image, 1, 4, [1.0_dp, 1.0_dp, 1.0_dp, 1.0_dp], "palette 3")

        ! Sixteen-bit samples are normalized by 65535, not truncated to 8 bit.
        raw_rgb16 = [0, 255, 255, 0, 0, 128, 0, 0, 0, 255, 255, 64, 0]
        call make_png("tests/out/load_image_rgb16.png", 2, 1, 16, 2, raw_rgb16)
        call load_image("tests/out/load_image_rgb16.png", image, status)
        call require_ok(status, "loading 16-bit RGB PNG")
        call expect_shape(image, 1, 2, 3, "16-bit RGB PNG")
        call expect_pixel(image, 1, 1, [1.0_dp, 0.0_dp, 32768.0_dp/65535.0_dp], "16-bit RGB")
        call expect_pixel(image, 1, 2, [0.0_dp, 1.0_dp, 16384.0_dp/65535.0_dp], "16-bit RGB")

        ! Adam7 passes, with a different RGBA value at every pixel.
        call make_interlaced("tests/out/load_image_interlaced.png")
        call load_image("tests/out/load_image_interlaced.png", image, status)
        call require_ok(status, "loading Adam7 PNG")
        call expect_shape(image, 5, 5, 4, "Adam7 PNG")
        do y = 1, 5
            do x = 1, 5
                xx = x - 1
                yy = y - 1
                r = xx*40 + yy*10
                g = 255 - xx*30
                b = yy*50
                a = (xx + yy)*20
                call expect_pixel(image, y, x, [real(r, dp)/255.0_dp, &
                                                real(g, dp)/255.0_dp, &
                                                real(b, dp)/255.0_dp, &
                                                real(a, dp)/255.0_dp], "Adam7 PNG")
            end do
        end do

        ! Runtime failures are returned and leave the output unallocated.
        call load_image("tests/out/no-such-image.png", image, status)
        if (status%ok()) error stop "load_image: missing file returned success"
        if (allocated(image)) error stop "load_image: missing file allocated output"
        call write_bytes("tests/out/load_image_bad.png", "not a PNG", status)
        call require_ok(status, "writing malformed image")
        call load_image("tests/out/load_image_bad.png", image, status)
        if (status%ok()) error stop "load_image: malformed file returned success"
        if (allocated(image)) error stop "load_image: malformed file allocated output"
    end subroutine load_image_check

    subroutine require_ok(status, what)
        type(status_t), intent(in) :: status
        character(len=*), intent(in) :: what
        if (.not. status%ok()) then
            write (*, "(a)") "load_image test: "//what//": "//trim(status%message)
            error stop "load_image: unexpected status"
        end if
    end subroutine require_ok

    subroutine expect_shape(image, nr, nc, nch, what)
        real(dp), allocatable, intent(in) :: image(:, :, :)
        integer, intent(in) :: nr, nc, nch
        character(len=*), intent(in) :: what
        if (.not. allocated(image)) error stop "load_image: missing output array"
        if (size(image, 1) /= nr .or. size(image, 2) /= nc .or. size(image, 3) /= nch) then
            write (*, *) "load_image test: wrong shape for ", what, ": ", &
                size(image, 1), size(image, 2), size(image, 3)
            error stop "load_image: wrong output shape"
        end if
    end subroutine expect_shape

    subroutine expect_pixel(image, y, x, expected, what)
        real(dp), intent(in) :: image(:, :, :), expected(:)
        integer, intent(in) :: y, x
        character(len=*), intent(in) :: what
        if (size(expected) /= size(image, 3)) error stop "load_image: wrong expected channel count"
        if (any(.not. ieee_is_finite(image(y, x, :)))) &
            error stop "load_image: nonfinite pixel value"
        if (any(image(y, x, :) < 0.0_dp .or. image(y, x, :) > 1.0_dp)) &
            error stop "load_image: pixel outside 0..1"
        if (any(abs(image(y, x, :) - expected) > 1.0e-12_dp)) then
            write (*, "(a)") "load_image test: pixel mismatch: "//what
            write (*, *) "got      ", image(y, x, :)
            write (*, *) "expected ", expected
            error stop "load_image: wrong pixel values"
        end if
    end subroutine expect_pixel

    ! Write a non-interlaced or Adam7 PNG using one stored deflate block.
    subroutine make_png(path, w, h, depth, ctype, raw, palette, trns, interlace, split_idat, zstream)
        character(len=*), intent(in) :: path
        integer, intent(in) :: w, h, depth, ctype, raw(:)
        integer, intent(in), optional :: palette(:), trns(:), interlace, zstream(:)
        logical, intent(in), optional :: split_idat
        type(byte_buf_t) :: out
        type(status_t) :: status
        integer :: ihdr(13), cut
        integer, allocatable :: z(:)
        integer :: interlace_value, i
        character(len=:), allocatable :: bytes

        interlace_value = 0
        if (present(interlace)) interlace_value = interlace
        ihdr = 0
        ihdr(1:4) = u32_bytes(int(w, int64))
        ihdr(5:8) = u32_bytes(int(h, int64))
        ihdr(9) = depth
        ihdr(10) = ctype
        ihdr(13) = interlace_value
        call push_array(out, [137, 80, 78, 71, 13, 10, 26, 10])
        call push_chunk(out, "IHDR", ihdr)
        if (present(palette)) call push_chunk(out, "PLTE", palette)
        if (present(trns)) call push_chunk(out, "tRNS", trns)
        if (present(zstream)) then
            allocate(z(size(zstream)), source = zstream)
        else
            allocate(z(size(raw) + 11))
            z = stored_zlib(raw)
        end if
        if (present(split_idat)) then
            if (split_idat) then
                cut = max(1, size(z)/2)
                call push_chunk(out, "IDAT", z(1:cut))
                call push_chunk(out, "IDAT", z(cut + 1:))
            else
                call push_chunk(out, "IDAT", z)
            end if
        else
            call push_chunk(out, "IDAT", z)
        end if
        call push_chunk(out, "IEND", [integer ::])
        bytes = to_string(out)
        call write_bytes(path, bytes, status)
        if (.not. status%ok()) then
            write (*, "(a)") trim(status%message)
            error stop "load_image test: cannot write generated PNG"
        end if
    end subroutine make_png

    subroutine make_interlaced(path)
        character(len=*), intent(in) :: path
        type(byte_buf_t) :: raw
        integer :: x0(7), y0(7), dx(7), dy(7)
        integer :: pass, x, y, r, g, b, a

        x0 = [0, 4, 0, 2, 0, 1, 0]
        y0 = [0, 0, 4, 0, 2, 0, 1]
        dx = [8, 8, 4, 4, 2, 2, 1]
        dy = [8, 8, 8, 4, 4, 2, 2]
        do pass = 1, 7
            if (x0(pass) >= 5) cycle
            do y = y0(pass), 4, dy(pass)
                call push(raw, 0)  ! filter: None
                do x = x0(pass), 4, dx(pass)
                    r = x*40 + y*10
                    g = 255 - x*30
                    b = y*50
                    a = (x + y)*20
                    call push(raw, r)
                    call push(raw, g)
                    call push(raw, b)
                    call push(raw, a)
                end do
            end do
        end do
        call make_png(path, 5, 5, 8, 6, raw%b(1:raw%n), interlace=1)
    end subroutine make_interlaced

    function stored_zlib(raw) result(z)
        integer, intent(in) :: raw(:)
        integer, allocatable :: z(:)
        integer :: n, adler(4)
        integer(int64) :: checksum

        n = size(raw)
        if (n > 65535) error stop "load_image test: stored block is too large"
        allocate (z(n + 11))
        z(1) = 120
        z(2) = 1
        z(3) = 1                 ! final, stored block
        z(4) = iand(n, 255)
        z(5) = iand(ishft(n, -8), 255)
        z(6) = iand(not(n), 255)
        z(7) = iand(ishft(not(n), -8), 255)
        if (n > 0) z(8:7 + n) = raw
        checksum = test_adler32(raw, n)
        adler = u32_bytes(checksum)
        z(8 + n:11 + n) = adler
    end function stored_zlib

    subroutine push_chunk(buf, name, data)
        type(byte_buf_t), intent(inout) :: buf
        character(len=*), intent(in) :: name
        integer, intent(in) :: data(:)
        integer, allocatable :: payload(:)
        integer(int64) :: checksum
        integer :: i

        allocate (payload(4 + size(data)))
        do i = 1, 4
            payload(i) = iachar(name(i:i))
        end do
        if (size(data) > 0) payload(5:) = data
        call push_u32(buf, int(size(data), int64))
        call push_array(buf, payload)
        checksum = test_crc32(payload, size(payload))
        call push_u32(buf, checksum)
        deallocate (payload)
    end subroutine push_chunk

    subroutine push(buf, value)
        type(byte_buf_t), intent(inout) :: buf
        integer, intent(in) :: value
        integer, allocatable :: larger(:)

        if (.not. allocated(buf%b)) allocate (buf%b(256))
        if (buf%n >= size(buf%b)) then
            allocate (larger(2*size(buf%b)))
            larger(1:buf%n) = buf%b(1:buf%n)
            call move_alloc(larger, buf%b)
        end if
        buf%n = buf%n + 1
        buf%b(buf%n) = iand(value, 255)
    end subroutine push

    subroutine push_array(buf, values)
        type(byte_buf_t), intent(inout) :: buf
        integer, intent(in) :: values(:)
        integer :: i
        do i = 1, size(values)
            call push(buf, values(i))
        end do
    end subroutine push_array

    subroutine push_u32(buf, value)
        type(byte_buf_t), intent(inout) :: buf
        integer(int64), intent(in) :: value
        call push(buf, int(iand(ishft(value, -24), 255_int64)))
        call push(buf, int(iand(ishft(value, -16), 255_int64)))
        call push(buf, int(iand(ishft(value, -8), 255_int64)))
        call push(buf, int(iand(value, 255_int64)))
    end subroutine push_u32

    function u32_bytes(value) result(bytes)
        integer(int64), intent(in) :: value
        integer :: bytes(4)
        bytes(1) = int(iand(ishft(value, -24), 255_int64))
        bytes(2) = int(iand(ishft(value, -16), 255_int64))
        bytes(3) = int(iand(ishft(value, -8), 255_int64))
        bytes(4) = int(iand(value, 255_int64))
    end function u32_bytes

    function to_string(buf) result(bytes)
        type(byte_buf_t), intent(in) :: buf
        character(len=:), allocatable :: bytes
        integer :: i
        allocate (character(len=buf%n) :: bytes)
        do i = 1, buf%n
            bytes(i:i) = achar(buf%b(i))
        end do
    end function to_string

    integer(int64) function test_crc32(buf, n) result(c)
        integer, intent(in) :: buf(:), n
        integer :: i, j
        c = 4294967295_int64
        do i = 1, n
            c = ieor(c, int(buf(i), int64))
            do j = 1, 8
                if (iand(c, 1_int64) /= 0_int64) then
                    c = ieor(ishft(c, -1), 3988292384_int64)
                else
                    c = ishft(c, -1)
                end if
            end do
        end do
        c = ieor(c, 4294967295_int64)
    end function test_crc32

    integer(int64) function test_adler32(buf, n) result(a)
        integer, intent(in) :: buf(:), n
        integer(int64) :: s1, s2
        integer :: i
        s1 = 1_int64
        s2 = 0_int64
        do i = 1, n
            s1 = mod(s1 + int(buf(i), int64), 65521_int64)
            s2 = mod(s2 + s1, 65521_int64)
        end do
        a = s2*65536_int64 + s1
    end function test_adler32

end module test_load_image
