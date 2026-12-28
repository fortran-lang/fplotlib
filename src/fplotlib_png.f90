! fplotlib_png — PNG encoding and decoding: filtering, deflate and chunks.
!
! Kept apart from the rasterizer because the two have nothing to say to each
! other: this module turns pixel buffers into file bytes and decodes PNG files,
! without depending on the rasterizer or on drawing code.
!
! The compressor is a real deflate rather than stored blocks. Stored blocks
! would be a dozen lines and would work, but a plot is mostly flat background,
! which is exactly what the row filters and LZ77 are good at: a typical figure
! comes out around thirty times smaller than it would uncompressed, which is
! the difference between a file worth attaching to an email and one that is
! not. Fixed Huffman codes are used rather than dynamic ones, which costs a
! few percent of size and saves the whole code-length-tree machinery.
!
! No zlib, no libpng, nothing to link.

module fplotlib_png
    use, intrinsic :: iso_fortran_env, only: int64
    use fplotlib_style, only: dp
    use fplotlib_status
    implicit none
    private

    ! zlib_compress is here rather than in the PDF backend because a PDF
    ! FlateDecode stream is the same zlib stream a PNG carries, and one
    ! compressor is enough.
    public :: png_encode, apng_encode, zlib_compress, png_decode

    ! LZ77 parameters. WSIZE is fixed by the format; CHAIN bounds how hard the
    ! matcher looks before settling, which is the usual size/speed dial.
    integer, parameter :: WSIZE = 32768
    integer, parameter :: HSIZE = 16384
    integer, parameter :: MIN_MATCH = 3, MAX_MATCH = 258
    integer, parameter :: CHAIN = 64

    ! IEND carries no payload.
    integer, parameter :: NO_DATA(0) = [integer ::]

    integer, parameter :: LEN_BASE(257:285) = [ &
        3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, &
        51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    integer, parameter :: LEN_EXTRA(257:285) = [ &
        0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, &
        3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    integer, parameter :: DIST_BASE(0:29) = [ &
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, &
        385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, &
        16385, 24577]
    integer, parameter :: DIST_EXTRA(0:29) = [ &
        0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, &
        9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    ! Precomputed IEEE 802.3 CRC-32 lookup table (polynomial 0xEDB88320).
    ! Kept as a compile-time parameter so there is no bit-by-bit CRC loop
    ! at runtime (avoids a GCC 16.1.0 -foptimize-crc miscompile and speeds
    ! up PNG chunk checksumming).
    integer, parameter :: CRC32_TABLE(0:255) = [ &
                  0,  1996959894,  -301047508, -1727442502,   124634137,  1886057615, &
         -379345611, -1637575261,   249268274,  2044508324,  -522852066, -1747789432, &
          162941995,  2125561021,  -407360249, -1866523247,   498536548,  1789927666, &
         -205950648, -2067906082,   450548861,  1843258603,  -187386543, -2083289657, &
          325883990,  1684777152,   -43845254, -1973040660,   335633487,  1661365465, &
          -99664541, -1928851979,   997073096,  1281953886,  -715111964, -1570279054, &
         1006888145,  1258607687,  -770865667, -1526024853,   901097722,  1119000684, &
         -608450090, -1396901568,   853044451,  1172266101,  -589951537, -1412350631, &
          651767980,  1373503546,  -925412992, -1076862698,   565507253,  1454621731, &
         -809855591, -1195530993,   671266974,  1594198024,  -972236366, -1324619484, &
          795835527,  1483230225, -1050600021, -1234817731,  1994146192,    31158534, &
        -1731059524,  -271249366,  1907459465,   112637215, -1614814043,  -390540237, &
         2013776290,   251722036, -1777751922,  -519137256,  2137656763,   141376813, &
        -1855689577,  -429695999,  1802195444,   476864866, -2056965928,  -228458418, &
         1812370925,   453092731, -2113342271,  -183516073,  1706088902,   314042704, &
        -1950435094,   -54949764,  1658658271,   366619977, -1932296973,   -69972891, &
         1303535960,   984961486, -1547960204,  -725929758,  1256170817,  1037604311, &
        -1529756563,  -740887301,  1131014506,   879679996, -1385723834,  -631195440, &
         1141124467,   855842277, -1442165665,  -586318647,  1342533948,   654459306, &
        -1106571248,  -921952122,  1466479909,   544179635, -1184443383,  -832445281, &
         1591671054,   702138776, -1328506846,  -942167884,  1504918807,   783551873, &
        -1212326853, -1061524307,  -306674912, -1698712650,    62317068,  1957810842, &
         -355121351, -1647151185,    81470997,  1943803523,  -480048366, -1805370492, &
          225274430,  2053790376,  -468791541, -1828061283,   167816743,  2097651377, &
         -267414716, -2029476910,   503444072,  1762050814,  -144550051, -2140837941, &
          426522225,  1852507879,   -19653770, -1982649376,   282753626,  1742555852, &
         -105259153, -1900089351,   397917763,  1622183637,  -690576408, -1580100738, &
          953729732,  1340076626,  -776247311, -1497606297,  1068828381,  1219638859, &
         -670225446, -1358292148,   906185462,  1090812512,  -547295293, -1469587627, &
          829329135,  1181335161,  -882789492, -1134132454,   628085408,  1382605366, &
         -871598187, -1156888829,   570562233,  1426400815,  -977650754, -1296233688, &
          733239954,  1555261956, -1026031705, -1244606671,   752459403,  1541320221, &
        -1687895376,  -328994266,  1969922972,    40735498, -1677130071,  -351390145, &
         1913087877,    83908371, -1782625662,  -491226604,  2075208622,   213261112, &
        -1831694693,  -438977011,  2094854071,   198958881, -2032938284,  -237706686, &
         1759359992,   534414190, -2118248755,  -155638181,  1873836001,   414664567, &
        -2012718362,   -15766928,  1711684554,   285281116, -1889165569,  -127750551, &
         1634467795,   376229701, -1609899400,  -686959890,  1308918612,   956543938, &
        -1486412191,  -799009033,  1231636301,  1047427035, -1362007478,  -640263460, &
         1088359270,   936918000, -1447252397,  -558129467,  1202900863,   817233897, &
        -1111625188,  -893730166,  1404277552,   615818150, -1160759803,  -841546093, &
         1423857449,   601450431, -1285129682, -1000256840,  1567103746,   711928724, &
        -1274298825, -1022587231,  1510334235,   755167117]

    ! A growable byte buffer with a bit-level cursor, since deflate codes are
    ! not byte aligned but PNG chunks are.
    type :: bitbuf_t
        integer, allocatable :: b(:)
        integer :: n = 0
        integer :: acc = 0
        integer :: nbits = 0
    end type bitbuf_t

    ! Keep a malformed header from requesting an unreasonable allocation.
    ! These are the same order of magnitude as the renderer's PNG limit.
    integer(int64), parameter :: MAX_IMAGE_PIXELS = 100000000_int64
    integer(int64), parameter :: MAX_RAW_BYTES = 1000000000_int64
    integer(int64), parameter :: PNG_MAX_DIMENSION = 2147483647_int64

    integer, parameter :: PNG_SIGNATURE(8) = [137, 80, 78, 71, 13, 10, 26, 10]

    ! Deflate length and distance codes, as in RFC 1951.
    integer, parameter :: LBASE(0:28) = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, &
        15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, &
        195, 227, 258]
    integer, parameter :: LEXT(0:28) = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, &
        2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    integer, parameter :: DBASE(0:29) = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, &
        33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, &
        3073, 4097, 6145, 8193, 12289, 16385, 24577]
    integer, parameter :: DEXT(0:29) = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, &
        5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    integer, parameter :: CLORDER(19) = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, &
        11, 4, 12, 3, 13, 2, 14, 1, 15]

    ! A byte stream read least significant bit first. Deflate packs both
    ! its Huffman codes and its stored-block headers this way.
    type :: bits_t
        integer, allocatable :: inp(:)
        integer :: ipos = 1
        integer :: bitbuf = 0
        integer :: bitcnt = 0
        logical :: error = .false.
    end type bits_t

    type :: huff_t
        integer :: count(0:15) = 0
        integer :: symbol(0:319) = 0
        logical :: error = .false.
    end type huff_t

    type :: png_info_t
        integer :: w = 0, h = 0
        integer :: depth = 0, ctype = -1, interlace = 0
        integer :: channels = 0, out_channels = 0
        logical :: have_ihdr = .false., have_plte = .false., have_trns = .false.
        integer, allocatable :: palette(:, :), trns_alpha(:)
        integer :: trns_gray = 0, trns_rgb(3) = 0
    end type png_info_t

contains

    ! ------------------------------------------------------------------
    ! Byte buffer
    ! ------------------------------------------------------------------

    subroutine push(buf, v)
        type(bitbuf_t), intent(inout) :: buf
        integer, intent(in) :: v
        integer, allocatable :: t(:)

        if (.not. allocated(buf%b)) allocate (buf%b(65536))
        if (buf%n >= size(buf%b)) then
            allocate (t(2*size(buf%b)))
            t(1:buf%n) = buf%b(1:buf%n)
            call move_alloc(t, buf%b)
        end if
        buf%n = buf%n + 1
        buf%b(buf%n) = iand(v, 255)
    end subroutine push

    ! Deflate is little endian at the bit level: the first bit of the stream
    ! is the least significant bit of the first byte.
    subroutine put_bits(buf, code, nb)
        type(bitbuf_t), intent(inout) :: buf
        integer, intent(in) :: code, nb

        buf%acc = ior(buf%acc, ishft(code, buf%nbits))
        buf%nbits = buf%nbits + nb
        do while (buf%nbits >= 8)
            call push(buf, buf%acc)
            buf%acc = ishft(buf%acc, -8)
            buf%nbits = buf%nbits - 8
        end do
    end subroutine put_bits

    ! Huffman codes are written most significant bit first, the opposite of
    ! everything else in the stream, so they are reversed on the way out.
    subroutine put_code(buf, code, nb)
        type(bitbuf_t), intent(inout) :: buf
        integer, intent(in) :: code, nb
        integer :: i, r

        r = 0
        do i = 0, nb - 1
            if (btest(code, nb - 1 - i)) r = ibset(r, i)
        end do
        call put_bits(buf, r, nb)
    end subroutine put_code

    subroutine flush_bits(buf)
        type(bitbuf_t), intent(inout) :: buf

        if (buf%nbits > 0) then
            call push(buf, buf%acc)
            buf%acc = 0
            buf%nbits = 0
        end if
    end subroutine flush_bits

    ! ------------------------------------------------------------------
    ! Fixed Huffman alphabet, straight from RFC 1951 section 3.2.6.
    ! ------------------------------------------------------------------

    subroutine lit_code(sym, code, nb)
        integer, intent(in) :: sym
        integer, intent(out) :: code, nb

        if (sym <= 143) then
            code = 48 + sym; nb = 8
        else if (sym <= 255) then
            code = 400 + (sym - 144); nb = 9
        else if (sym <= 279) then
            code = sym - 256; nb = 7
        else
            code = 192 + (sym - 280); nb = 8
        end if
    end subroutine lit_code

    subroutine emit_literal(buf, v)
        type(bitbuf_t), intent(inout) :: buf
        integer, intent(in) :: v
        integer :: c, nb

        call lit_code(v, c, nb)
        call put_code(buf, c, nb)
    end subroutine emit_literal

    subroutine emit_match(buf, len, dist)
        type(bitbuf_t), intent(inout) :: buf
        integer, intent(in) :: len, dist
        integer :: s, c, nb, d

        do s = 285, 257, -1
            if (len >= LEN_BASE(s)) exit
        end do
        if (s == 285 .and. len < 258) s = 284
        call lit_code(s, c, nb)
        call put_code(buf, c, nb)
        if (LEN_EXTRA(s) > 0) call put_bits(buf, len - LEN_BASE(s), LEN_EXTRA(s))

        do d = 29, 0, -1
            if (dist >= DIST_BASE(d)) exit
        end do
        call put_code(buf, d, 5)
        if (DIST_EXTRA(d) > 0) call put_bits(buf, dist - DIST_BASE(d), DIST_EXTRA(d))
    end subroutine emit_match

    ! ------------------------------------------------------------------
    ! Deflate: greedy LZ77 over a hash chain, fixed Huffman output.
    ! ------------------------------------------------------------------

    function deflate(src, n) result(out)
        integer, intent(in) :: src(:), n
        integer, allocatable :: out(:)
        type(bitbuf_t) :: buf
        integer, allocatable :: head(:), prev(:)
        integer :: i, h, j, k, best_len, best_dist, cur, limit, mlen, nchain

        allocate (head(0:HSIZE - 1), prev(0:WSIZE - 1))
        head = 0
        prev = 0

        call put_bits(buf, 1, 1)   ! final block
        call put_bits(buf, 1, 2)   ! fixed Huffman

        i = 1
        do while (i <= n)
            best_len = 0
            best_dist = 0
            if (i + MIN_MATCH - 1 <= n) then
                h = hash3(src(i), src(i + 1), src(i + 2))
                cur = head(h)
                nchain = 0
                do while (cur > 0 .and. nchain < CHAIN)
                    if (i - cur >= WSIZE) exit
                    limit = min(MAX_MATCH, n - i + 1)
                    mlen = 0
                    do k = 0, limit - 1
                        if (src(cur + k) /= src(i + k)) exit
                        mlen = mlen + 1
                    end do
                    if (mlen > best_len) then
                        best_len = mlen
                        best_dist = i - cur
                        if (mlen >= MAX_MATCH) exit
                    end if
                    cur = prev(iand(cur, WSIZE - 1))
                    nchain = nchain + 1
                end do
            end if

            if (best_len >= MIN_MATCH) then
                call emit_match(buf, best_len, best_dist)
                do j = i, i + best_len - 1
                    if (j + MIN_MATCH - 1 <= n) then
                        h = hash3(src(j), src(j + 1), src(j + 2))
                        prev(iand(j, WSIZE - 1)) = head(h)
                        head(h) = j
                    end if
                end do
                i = i + best_len
            else
                call emit_literal(buf, src(i))
                if (i + MIN_MATCH - 1 <= n) then
                    h = hash3(src(i), src(i + 1), src(i + 2))
                    prev(iand(i, WSIZE - 1)) = head(h)
                    head(h) = i
                end if
                i = i + 1
            end if
        end do

        call emit_literal(buf, 256)   ! end of block
        call flush_bits(buf)

        allocate (out(buf%n))
        if (buf%n > 0) out = buf%b(1:buf%n)
    end function deflate

    ! Zlib's rolling hash, folded over three bytes. Deliberately not a
    ! multiplicative hash: the usual 2654435761 constant does not fit in a
    ! default integer, and a shift-xor mix costs nothing here.
    pure function hash3(a, b, c) result(h)
        integer, intent(in) :: a, b, c
        integer :: h

        h = iand(ieor(ishft(a, 5), b), HSIZE - 1)
        h = iand(ieor(ishft(h, 5), c), HSIZE - 1)
    end function hash3

    ! ------------------------------------------------------------------
    ! Checksums
    ! ------------------------------------------------------------------

    function crc32(buf, n) result(c)
        integer, intent(in) :: buf(:), n
        integer :: c, i

        c = -1
        do i = 1, n
            c = ieor(iand(ishft(c, -8), 16777215), &
                     CRC32_TABLE(iand(ieor(c, buf(i)), 255)))
        end do
        c = not(c)
    end function crc32

    function adler32(buf, n) result(a)
        integer, intent(in) :: buf(:), n
        integer :: a, s1, s2, i, iend

        s1 = 1
        s2 = 0
        i = 1
        do while (i <= n)
            iend = min(n, i + 2047)
            do while (i <= iend)
                s1 = s1 + buf(i)
                s2 = s2 + s1
                i = i + 1
            end do
            s1 = mod(s1, 65521)
            s2 = mod(s2, 65521)
        end do
        ! s2 reaches past 32767, so the sum is formed in 64 bits and given
        ! the same 32 bits a wrapping multiply would, without the overflow.
        a = int(ibits(int(s2, int64)*65536_int64 + int(s1, int64), 0, 31), kind(a))
        if (s2 >= 32768) a = ibset(a, 31)
    end function adler32

    ! ------------------------------------------------------------------
    ! Row filtering. PNG lets each row pick its own predictor; libpng's rule
    ! of thumb is to take whichever leaves the smallest total magnitude, on
    ! the grounds that small residuals are what deflate compresses best.
    ! It matters here: a plot has many identical rows, and the Up filter
    ! turns those into runs of zeros.
    ! ------------------------------------------------------------------

    pure function paeth(a, b, c) result(p)
        integer, intent(in) :: a, b, c
        integer :: p, pa, pb, pc

        pa = abs(b - c)
        pb = abs(a - c)
        pc = abs(a + b - 2*c)
        if (pa <= pb .and. pa <= pc) then
            p = a
        else if (pb <= pc) then
            p = b
        else
            p = c
        end if
    end function paeth

    ! ------------------------------------------------------------------
    ! Encode an RGBA buffer, row major from the top left, as PNG bytes.
    ! ------------------------------------------------------------------

    function png_encode(w, h, rgba) result(bytes)
        integer, intent(in) :: w, h
        integer, intent(in) :: rgba(4, w, h)
        character(len=:), allocatable :: bytes
        type(bitbuf_t) :: out

        call push_signature(out)
        call ihdr(out, w, h, 6)
        call chunk(out, "IDAT", filtered_zlib(w, h, 4, rgba))
        call chunk(out, "IEND", NO_DATA)
        bytes = to_string(out)
    end function png_encode

    ! ------------------------------------------------------------------
    ! Encode nframes RGB frames as an animated PNG. pix holds the frames as
    ! packed RGB bytes, one after another, as the animation reel keeps them.
    ! A delay is delay_num/delay_den seconds; loop true repeats forever.
    ! Every frame is a full, opaque replacement of the canvas, so the first
    ! frame is also the default image that viewers without APNG support show.
    ! ------------------------------------------------------------------

    function apng_encode(w, h, nframes, pix, delay_num, delay_den, loop) result(bytes)
        integer, intent(in) :: w, h, nframes, delay_num, delay_den
        character(len=*), intent(in) :: pix
        logical, intent(in) :: loop
        character(len=:), allocatable :: bytes
        integer, allocatable :: rgb(:, :, :), z(:), d(:)
        integer :: f, x, y, c, k, seq, base, nz
        type(bitbuf_t) :: out

        allocate (rgb(3, w, h))
        call push_signature(out)
        call ihdr(out, w, h, 2)

        allocate (d(8))
        call be32(nframes, d(1:4))
        d(5:8) = 0                  ! zero plays forever
        if (.not. loop) call be32(1, d(5:8))
        call chunk(out, "acTL", d)
        deallocate (d)

        seq = 0
        do f = 1, nframes
            base = (f - 1)*3*w*h
            do concurrent (y = 1:h, x = 1:w, c = 1:3)
                k = base + (y - 1)*3*w + (x - 1)*3 + c
                rgb(c, x, y) = iachar(pix(k:k))
            end do

            allocate (d(26))
            call be32(seq, d(1:4))
            call be32(w, d(5:8))
            call be32(h, d(9:12))
            d(13:20) = 0            ! x and y offset
            d(21) = iand(ishft(delay_num, -8), 255)
            d(22) = iand(delay_num, 255)
            d(23) = iand(ishft(delay_den, -8), 255)
            d(24) = iand(delay_den, 255)
            d(25) = 0               ! dispose: leave the canvas as it is
            d(26) = 0               ! blend: replace
            call chunk(out, "fcTL", d)
            deallocate (d)
            seq = seq + 1

            z = filtered_zlib(w, h, 3, rgb)
            if (f == 1) then
                call chunk(out, "IDAT", z)
            else
                nz = size(z)
                allocate (d(4 + nz))
                call be32(seq, d(1:4))
                d(5:) = z
                call chunk(out, "fdAT", d)
                deallocate (d)
                seq = seq + 1
            end if
        end do

        call chunk(out, "IEND", NO_DATA)
        bytes = to_string(out)
    end function apng_encode

    subroutine push_signature(out)
        type(bitbuf_t), intent(inout) :: out

        call push(out, 137); call push(out, 80); call push(out, 78)
        call push(out, 71); call push(out, 13); call push(out, 10)
        call push(out, 26); call push(out, 10)
    end subroutine push_signature

    function to_string(out) result(bytes)
        type(bitbuf_t), intent(in) :: out
        character(len=:), allocatable :: bytes
        integer :: i

        allocate (character(len=out%n) :: bytes)
        do i = 1, out%n
            bytes(i:i) = achar(out%b(i))
        end do
    end function to_string

    ! The zlib stream of an image's scanlines, each filtered with whichever of
    ! the five PNG filters looks cheapest. px is bpp interleaved channels.
    function filtered_zlib(w, h, bpp, px) result(z)
        integer, intent(in) :: w, h, bpp
        integer, intent(in) :: px(bpp, w, h)
        integer, allocatable :: z(:)
        integer, allocatable :: raw(:), comp(:), cur(:), up(:), try(:), best(:)
        integer :: stride, nraw, x, y, c, i, p, f, score, bscore, bf
        integer :: a_, b_, c_, v

        stride = w*bpp
        nraw = h*(stride + 1)
        allocate (raw(nraw), cur(stride), up(stride), try(stride), best(stride))
        up = 0
        p = 0

        do y = 1, h
            i = 0
            do x = 1, w
                do c = 1, bpp
                    i = i + 1
                    cur(i) = iand(px(c, x, y), 255)
                end do
            end do

            bf = 0
            bscore = huge(0)
            do f = 0, 4
                score = 0
                select case (f)
                case (0)
                    do i = 1, stride
                        v = cur(i)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                case (1)
                    do i = 1, min(bpp, stride)
                        v = cur(i)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                    do i = bpp + 1, stride
                        v = iand(cur(i) - cur(i - bpp), 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                case (2)
                    do i = 1, stride
                        v = iand(cur(i) - up(i), 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                case (3)
                    do i = 1, min(bpp, stride)
                        v = iand(cur(i) - up(i)/2, 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                    do i = bpp + 1, stride
                        v = iand(cur(i) - (cur(i - bpp) + up(i))/2, 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                case default
                    do i = 1, min(bpp, stride)
                        v = iand(cur(i) - paeth(0, up(i), 0), 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                    do i = bpp + 1, stride
                        a_ = cur(i - bpp)
                        b_ = up(i)
                        c_ = up(i - bpp)
                        v = iand(cur(i) - paeth(a_, b_, c_), 255)
                        try(i) = v
                        if (v > 127) v = v - 256
                        score = score + abs(v)
                    end do
                end select
                if (score < bscore) then
                    bscore = score
                    bf = f
                    best = try
                end if
            end do

            p = p + 1
            raw(p) = bf
            raw(p + 1:p + stride) = best(1:stride)
            p = p + stride
            up = cur
        end do

        comp = deflate(raw, nraw)
        z = zlib_wrap(comp, raw, nraw)
    end function filtered_zlib

    ! Bytes in, a zlib stream out. Unlike a PNG the caller supplies its own
    ! layout, so nothing is filtered here.
    function zlib_compress(src) result(bytes)
        integer, intent(in) :: src(:)
        character(len=:), allocatable :: bytes
        integer, allocatable :: z(:)
        integer :: i, n

        n = size(src)
        z = zlib_wrap(deflate(src, n), src, n)
        allocate (character(len=size(z)) :: bytes)
        do i = 1, size(z)
            bytes(i:i) = achar(z(i))
        end do
    end function zlib_compress

    function zlib_wrap(comp, raw, nraw) result(z)
        integer, intent(in) :: comp(:), raw(:), nraw
        integer, allocatable :: z(:)
        integer :: n, a

        n = size(comp)
        allocate (z(n + 6))
        z(1) = 120        ! deflate, 32K window
        z(2) = 1          ! check bits, no preset dictionary
        z(3:n + 2) = comp
        a = adler32(raw, nraw)
        z(n + 3) = iand(ishft(a, -24), 255)
        z(n + 4) = iand(ishft(a, -16), 255)
        z(n + 5) = iand(ishft(a, -8), 255)
        z(n + 6) = iand(a, 255)
    end function zlib_wrap

    subroutine ihdr(out, w, h, ctype)
        type(bitbuf_t), intent(inout) :: out
        integer, intent(in) :: w, h, ctype
        integer :: d(13)

        call be32(w, d(1:4))
        call be32(h, d(5:8))
        d(9) = 8      ! bit depth
        d(10) = ctype ! 2 truecolor, 6 truecolor with alpha
        d(11) = 0     ! deflate
        d(12) = 0     ! adaptive filtering
        d(13) = 0     ! no interlace
        call chunk(out, "IHDR", d)
    end subroutine ihdr

    pure subroutine be32(v, d)
        integer, intent(in) :: v
        integer, intent(out) :: d(4)

        d(1) = iand(ishft(v, -24), 255)
        d(2) = iand(ishft(v, -16), 255)
        d(3) = iand(ishft(v, -8), 255)
        d(4) = iand(v, 255)
    end subroutine be32

    subroutine chunk(out, name, data)
        type(bitbuf_t), intent(inout) :: out
        character(len=4), intent(in) :: name
        integer, intent(in) :: data(:)
        integer :: d(4), i, n
        integer, allocatable :: tc(:)

        n = size(data)
        call be32(n, d)
        do i = 1, 4
            call push(out, d(i))
        end do
        allocate (tc(4 + n))
        do i = 1, 4
            tc(i) = iachar(name(i:i))
            call push(out, tc(i))
        end do
        if (n > 0) tc(5:4 + n) = data
        do i = 1, n
            call push(out, data(i))
        end do
        call be32(crc32(tc, 4 + n), d)
        do i = 1, 4
            call push(out, d(i))
        end do
    end subroutine chunk

    ! ------------------------------------------------------------------
    ! PNG container
    ! ------------------------------------------------------------------

    subroutine png_decode(data, image, status)
        character(len=*), intent(in) :: data
        real(dp), allocatable, intent(out) :: image(:, :, :)
        type(status_t), intent(out) :: status
        integer, allocatable :: b(:), idat(:), raw(:), cur(:), prev(:)
        real(dp), allocatable :: decoded(:, :, :)
        real(dp) :: pixel(4)
        type(png_info_t) :: info
        integer :: n, nz, p, pass, npass, pw, ph, rowbytes, bpp
        integer :: x0(7), y0(7), dx(7), dy(7)
        integer :: raw_pos, x, y, px, py, filter, bits_per_pixel
        integer(int64) :: npix, total, rowbytes64

        status = status_t()
        n = len(data)
        if (n < 8) then
            call set_status(status, ERROR_IO, "PNG: file is too short")
            return
        end if
        allocate (b(n))
        do p = 1, n
            b(p) = iachar(data(p:p))
        end do
        if (any(b(1:8) /= PNG_SIGNATURE)) then
            call set_status(status, ERROR_IO, "PNG: bad signature")
            return
        end if

        call parse_png(b, idat, nz, info, status)
        if (.not. status%ok()) return
        npix = int(info%w, int64)*int(info%h, int64)
        if (npix > MAX_IMAGE_PIXELS) then
            call set_status(status, ERROR_SIZE, "PNG: image has too many pixels")
            return
        end if
        info%out_channels = 3
        if (info%ctype == 4 .or. info%ctype == 6 .or. info%have_trns) &
            info%out_channels = 4

        bits_per_pixel = info%channels*info%depth
        if (info%interlace == 0) then
            npass = 1
            x0(1) = 1; y0(1) = 1; dx(1) = 1; dy(1) = 1
        else
            npass = 7
            x0 = [1, 5, 1, 3, 1, 2, 1]
            y0 = [1, 1, 5, 1, 3, 1, 2]
            dx = [8, 8, 4, 4, 2, 2, 1]
            dy = [8, 8, 8, 4, 4, 2, 2]
        end if

        ! Each pass has its own scanlines. Compute the exact inflated size
        ! before allocating, using 64-bit arithmetic for hostile headers.
        total = 0_int64
        do pass = 1, npass
            pw = 0
            ph = 0
            if (info%w >= x0(pass)) pw = (info%w - x0(pass))/dx(pass) + 1
            if (info%h >= y0(pass)) ph = (info%h - y0(pass))/dy(pass) + 1
            if (pw == 0 .or. ph == 0) cycle
            rowbytes64 = (int(pw, int64)*int(bits_per_pixel, int64) + 7_int64)/8_int64
            total = total + int(ph, int64)*(rowbytes64 + 1_int64)
            if (total > MAX_RAW_BYTES .or. total > int(huge(0), int64)) then
                call set_status(status, ERROR_SIZE, "PNG: inflated image is too large")
                return
            end if
        end do
        if (total <= 0_int64) then
            call set_status(status, ERROR_IO, "PNG: image has no scanlines")
            return
        end if
        allocate (raw(int(total)))
        call inflate(idat(1:nz), raw, status)
        if (.not. status%ok()) return

        allocate (decoded(info%h, info%w, 4))
        decoded = 0.0_dp
        raw_pos = 1
        bpp = max(1, (bits_per_pixel + 7)/8)
        do pass = 1, npass
            pw = 0
            ph = 0
            if (info%w >= x0(pass)) pw = (info%w - x0(pass))/dx(pass) + 1
            if (info%h >= y0(pass)) ph = (info%h - y0(pass))/dy(pass) + 1
            if (pw == 0 .or. ph == 0) cycle
            rowbytes64 = (int(pw, int64)*int(bits_per_pixel, int64) + 7_int64)/8_int64
            rowbytes = int(rowbytes64)
            allocate (cur(rowbytes), prev(rowbytes))
            prev = 0
            do py = 1, ph
                if (raw_pos + rowbytes > size(raw)) then
                    call set_status(status, ERROR_IO, "PNG: truncated scanline data")
                    return
                end if
                filter = raw(raw_pos)
                cur = raw(raw_pos + 1:raw_pos + rowbytes)
                call unfilter_row(filter, cur, prev, bpp, status)
                if (.not. status%ok()) return
                y = y0(pass) + (py - 1)*dy(pass)
                do px = 1, pw
                    x = x0(pass) + (px - 1)*dx(pass)
                    call store_pixel(info, cur, px, pixel, status)
                    if (.not. status%ok()) return
                    decoded(y, x, :) = pixel
                end do
                prev = cur
                raw_pos = raw_pos + rowbytes + 1
            end do
            deallocate (cur, prev)
        end do
        if (raw_pos /= size(raw) + 1) then
            call set_status(status, ERROR_IO, "PNG: scanline data has the wrong length")
            return
        end if

        if (info%out_channels == 4) then
            call move_alloc(decoded, image)
        else
            allocate (image(info%h, info%w, 3))
            image = decoded(:, :, 1:3)
            deallocate (decoded)
        end if
        status = status_t()
    end subroutine png_decode

    subroutine parse_png(b, idat, nz, info, status)
        integer, intent(in) :: b(:)
        integer, allocatable, intent(out) :: idat(:)
        integer, intent(out) :: nz
        type(png_info_t), intent(out) :: info
        type(status_t), intent(out) :: status
        integer :: n, p, ln, k, npal
        integer(int64) :: ln64, w64, h64
        character(len=4) :: typ
        logical :: have_iend, idat_seen, idat_ended

        status = status_t()
        n = size(b)
        p = 9
        nz = 0
        have_iend = .false.
        idat_seen = .false.
        idat_ended = .false.
        allocate (idat(n))
        do while (p <= n)
            if (n - p + 1 < 12) then
                call set_status(status, ERROR_IO, "PNG: truncated chunk header")
                return
            end if
            ln64 = be32_64(b, p)
            if (ln64 > int(n - p - 11, int64)) then
                call set_status(status, ERROR_IO, "PNG: truncated chunk")
                return
            end if
            ln = int(ln64)
            typ = achar(b(p + 4))//achar(b(p + 5))// &
                  achar(b(p + 6))//achar(b(p + 7))
            if (idat_seen .and. typ /= "IDAT") idat_ended = .true.
            if (crc32_u64(b(p + 4:p + 7 + ln), 4 + ln) /= be32_64(b, p + 8 + ln)) then
                call set_status(status, ERROR_IO, "PNG: chunk checksum mismatch")
                return
            end if

            select case (typ)
            case ("IHDR")
                if (p /= 9 .or. info%have_ihdr .or. ln /= 13) then
                    call set_status(status, ERROR_IO, "PNG: invalid IHDR chunk")
                    return
                end if
                w64 = be32_64(b, p + 8)
                h64 = be32_64(b, p + 12)
                if (w64 < 1_int64 .or. h64 < 1_int64 .or. &
                    w64 > PNG_MAX_DIMENSION .or. h64 > PNG_MAX_DIMENSION) then
                    call set_status(status, ERROR_SIZE, "PNG: invalid image dimensions")
                    return
                end if
                info%w = int(w64)
                info%h = int(h64)
                info%depth = b(p + 16)
                info%ctype = b(p + 17)
                info%interlace = b(p + 20)
                if (b(p + 18) /= 0 .or. b(p + 19) /= 0 .or. &
                    (info%interlace /= 0 .and. info%interlace /= 1)) then
                    call set_status(status, ERROR_IO, "PNG: unsupported compression, filter or interlace")
                    return
                end if
                call check_ihdr(info, status)
                if (.not. status%ok()) return
                info%have_ihdr = .true.
            case ("PLTE")
                if (.not. info%have_ihdr .or. info%have_plte .or. idat_seen .or. &
                    ln == 0 .or. ln > 768 .or. mod(ln, 3) /= 0) then
                    call set_status(status, ERROR_IO, "PNG: invalid PLTE chunk")
                    return
                end if
                if (info%ctype == 0 .or. info%ctype == 4) then
                    call set_status(status, ERROR_IO, "PNG: PLTE is not allowed for this colour type")
                    return
                end if
                npal = ln/3
                if (info%ctype == 3 .and. npal > 2**info%depth) then
                    call set_status(status, ERROR_IO, "PNG: palette has too many entries for its bit depth")
                    return
                end if
                allocate (info%palette(3, npal))
                do k = 1, npal
                    info%palette(:, k) = b(p + 8 + 3*(k - 1):p + 10 + 3*(k - 1))
                end do
                info%have_plte = .true.
            case ("tRNS")
                if (.not. info%have_ihdr .or. info%have_trns .or. idat_seen) then
                    call set_status(status, ERROR_IO, "PNG: invalid tRNS chunk")
                    return
                end if
                select case (info%ctype)
                case (0)
                    if (ln /= 2) then
                        call set_status(status, ERROR_IO, "PNG: invalid grayscale tRNS chunk")
                        return
                    end if
                    info%trns_gray = be16(b, p + 8)
                case (2)
                    if (ln /= 6) then
                        call set_status(status, ERROR_IO, "PNG: invalid RGB tRNS chunk")
                        return
                    end if
                    info%trns_rgb = [be16(b, p + 8), be16(b, p + 10), be16(b, p + 12)]
                case (3)
                    if (.not. info%have_plte) then
                        call set_status(status, ERROR_IO, "PNG: palette tRNS before PLTE")
                        return
                    end if
                    if (ln < 1 .or. ln > size(info%palette, 2)) then
                        call set_status(status, ERROR_IO, "PNG: invalid palette tRNS chunk")
                        return
                    end if
                    allocate (info%trns_alpha(ln))
                    info%trns_alpha = b(p + 8:p + 7 + ln)
                case default
                    call set_status(status, ERROR_IO, "PNG: tRNS is not allowed for this colour type")
                    return
                end select
                info%have_trns = .true.
            case ("IDAT")
                if (.not. info%have_ihdr) then
                    call set_status(status, ERROR_IO, "PNG: IDAT before IHDR")
                    return
                end if
                if (idat_ended) then
                    call set_status(status, ERROR_IO, "PNG: IDAT chunks must be consecutive")
                    return
                end if
                idat_seen = .true.
                if (info%ctype == 3 .and. .not. info%have_plte) then
                    call set_status(status, ERROR_IO, "PNG: palette image has no PLTE")
                    return
                end if
                if (ln > 0) idat(nz + 1:nz + ln) = b(p + 8:p + 7 + ln)
                nz = nz + ln
            case ("IEND")
                if (ln /= 0) then
                    call set_status(status, ERROR_IO, "PNG: invalid IEND chunk")
                    return
                end if
                have_iend = .true.
                p = p + 12 + ln
                if (p <= n) then
                    call set_status(status, ERROR_IO, "PNG: data after IEND chunk")
                    return
                end if
                exit
            case default
                ! Ancillary chunks can be skipped. An unknown critical chunk
                ! means this decoder cannot safely interpret the image.
                if (iand(b(p + 4), 32) == 0) then
                    call set_status(status, ERROR_IO, "PNG: unknown critical chunk "//typ)
                    return
                end if
            end select
            p = p + 12 + ln
        end do
        if (.not. have_iend) then
            call set_status(status, ERROR_IO, "PNG: missing IEND chunk")
            return
        end if
        if (nz <= 0) then
            call set_status(status, ERROR_IO, "PNG: no image data")
            return
        end if
        if (info%ctype == 3 .and. .not. info%have_plte) then
            call set_status(status, ERROR_IO, "PNG: palette image has no PLTE")
            return
        end if
    end subroutine parse_png

    subroutine check_ihdr(info, status)
        type(png_info_t), intent(inout) :: info
        type(status_t), intent(out) :: status

        status = status_t()
        select case (info%ctype)
        case (0)
            info%channels = 1
            select case (info%depth)
            case (1, 2, 4, 8, 16)
            case default
                call set_status(status, ERROR_IO, "PNG: invalid grayscale bit depth")
                return
            end select
        case (2)
            info%channels = 3
            if (info%depth /= 8 .and. info%depth /= 16) then
                call set_status(status, ERROR_IO, "PNG: invalid RGB bit depth")
                return
            end if
        case (3)
            info%channels = 1
            select case (info%depth)
            case (1, 2, 4, 8)
            case default
                call set_status(status, ERROR_IO, "PNG: invalid palette bit depth")
                return
            end select
        case (4)
            info%channels = 2
            if (info%depth /= 8 .and. info%depth /= 16) then
                call set_status(status, ERROR_IO, "PNG: invalid grayscale-alpha bit depth")
                return
            end if
        case (6)
            info%channels = 4
            if (info%depth /= 8 .and. info%depth /= 16) then
                call set_status(status, ERROR_IO, "PNG: invalid RGBA bit depth")
                return
            end if
        case default
            call set_status(status, ERROR_IO, "PNG: unsupported colour type")
            return
        end select
    end subroutine check_ihdr

    ! ------------------------------------------------------------------
    ! Inflate (zlib wrapper, stored/fixed/dynamic deflate blocks)
    ! ------------------------------------------------------------------

    subroutine inflate(z, out, status)
        integer, intent(in) :: z(:)
        integer, intent(inout) :: out(:)
        type(status_t), intent(out) :: status
        type(bits_t) :: s
        type(huff_t) :: lc, dc
        integer :: opos, last, btype, n, nlen, ndist, ncode
        integer :: sym, rep, prev, i
        integer :: lens(0:319), dl(0:31)
        integer(int64) :: expected_adler, actual_adler

        status = status_t()
        if (size(z) < 6) then
            call inflate_error("truncated zlib stream")
            return
        end if
        if (iand(z(1), 15) /= 8 .or. iand(z(2), 32) /= 0 .or. ishft(z(1), -4) > 7) then
            call inflate_error("unsupported zlib header")
            return
        end if
        if (mod(int(z(1), int64)*256_int64 + int(z(2), int64), 31_int64) /= 0_int64) then
            call inflate_error("bad zlib header check")
            return
        end if
        allocate (s%inp(size(z) - 6))
        if (size(s%inp) > 0) s%inp = z(3:size(z) - 4)

        opos = 0
        do
            last = getbits(s, 1)
            btype = getbits(s, 2)
            if (s%error) then
                call inflate_error("truncated deflate block header")
                return
            end if
            select case (btype)
            case (0)
                ! Discard the remaining bits in the current byte. ipos
                ! already points at the next unread byte.
                s%bitbuf = 0
                s%bitcnt = 0
                if (s%ipos + 3 > size(s%inp)) then
                    call inflate_error("truncated stored block")
                    return
                end if
                n = s%inp(s%ipos) + 256*s%inp(s%ipos + 1)
                nlen = s%inp(s%ipos + 2) + 256*s%inp(s%ipos + 3)
                if (iand(n, 65535) /= iand(not(nlen), 65535)) then
                    call inflate_error("stored block length check failed")
                    return
                end if
                s%ipos = s%ipos + 4
                if (n > size(out) - opos .or. s%ipos + n - 1 > size(s%inp)) then
                    call inflate_error("stored block exceeds its output or input")
                    return
                end if
                if (n > 0) out(opos + 1:opos + n) = s%inp(s%ipos:s%ipos + n - 1)
                opos = opos + n
                s%ipos = s%ipos + n
            case (1)
                lens(0:143) = 8
                lens(144:255) = 9
                lens(256:279) = 7
                lens(280:287) = 8
                call build(lc, lens, 288)
                lens(0:29) = 5
                call build(dc, lens, 30)
                if (lc%error .or. dc%error) then
                    call inflate_error("invalid fixed Huffman tree")
                    return
                end if
                call codes(s, lc, dc, out, opos)
            case (2)
                nlen = getbits(s, 5) + 257
                ndist = getbits(s, 5) + 1
                ncode = getbits(s, 4) + 4
                if (s%error) then
                    call inflate_error("truncated dynamic block header")
                    return
                end if
                if (nlen > 286 .or. ndist > 32) then
                    call inflate_error("invalid dynamic block counts")
                    return
                end if
                lens = 0
                do i = 1, ncode
                    lens(CLORDER(i)) = getbits(s, 3)
                    if (s%error) then
                        call inflate_error("truncated code-length alphabet")
                        return
                    end if
                end do
                call build(lc, lens, 19)
                if (lc%error) then
                    call inflate_error("invalid code-length Huffman tree")
                    return
                end if
                i = 0
                do while (i < nlen + ndist)
                    sym = decode(s, lc)
                    if (s%error) then
                        call inflate_error("invalid code-length symbol")
                        return
                    end if
                    if (sym < 16) then
                        lens(i) = sym
                        i = i + 1
                    else
                        prev = 0
                        if (sym == 16) then
                            if (i == 0) then
                                call inflate_error("code-length repeat has no predecessor")
                                return
                            end if
                            prev = lens(i - 1)
                            rep = 3 + getbits(s, 2)
                        else if (sym == 17) then
                            rep = 3 + getbits(s, 3)
                        else if (sym == 18) then
                            rep = 11 + getbits(s, 7)
                        else
                            call inflate_error("invalid code-length symbol")
                            return
                        end if
                        if (s%error) then
                            call inflate_error("truncated code-length repeat")
                            return
                        end if
                        if (i + rep > nlen + ndist) then
                            call inflate_error("code-length repeat exceeds the alphabet")
                            return
                        end if
                        lens(i:i + rep - 1) = prev
                        i = i + rep
                    end if
                end do
                dl = 0
                dl(0:ndist - 1) = lens(nlen:nlen + ndist - 1)
                call build(lc, lens, nlen)
                call build(dc, dl, ndist)
                if (lc%error .or. dc%error) then
                    call inflate_error("invalid dynamic Huffman tree")
                    return
                end if
                call codes(s, lc, dc, out, opos)
            case default
                call inflate_error("reserved deflate block type")
                return
            end select
            if (s%error) then
                call inflate_error("invalid or truncated Huffman data")
                return
            end if
            if (last == 1) exit
        end do
        if (s%ipos /= size(s%inp) + 1) then
            call inflate_error("unused bytes after final deflate block")
            return
        end if
        if (opos /= size(out)) then
            call inflate_error("inflated data has the wrong length")
            return
        end if
        expected_adler = be32_64(z, size(z) - 3)
        actual_adler = adler32_u64(out, size(out))
        if (expected_adler /= actual_adler) then
            call inflate_error("zlib checksum mismatch")
            return
        end if
        status = status_t()
    contains
        subroutine inflate_error(message)
            character(len=*), intent(in) :: message
            call set_status(status, ERROR_IO, "PNG inflate: "//message)
        end subroutine inflate_error
    end subroutine inflate

    function getbits(s, n) result(v)
        type(bits_t), intent(inout) :: s
        integer, intent(in) :: n
        integer :: v, mask

        v = s%bitbuf
        if (s%error) return
        if (n < 0 .or. n > 16) then
            s%error = .true.
            return
        end if
        do while (s%bitcnt < n)
            if (s%ipos > size(s%inp)) then
                s%error = .true.
                return
            end if
            v = ior(v, ishft(s%inp(s%ipos), s%bitcnt))
            s%ipos = s%ipos + 1
            s%bitcnt = s%bitcnt + 8
        end do
        s%bitbuf = ishft(v, -n)
        s%bitcnt = s%bitcnt - n
        if (n == 0) then
            mask = 0
        else
            mask = ishft(1, n) - 1
        end if
        v = iand(v, mask)
    end function getbits

    subroutine build(h, lens, n)
        type(huff_t), intent(out) :: h
        integer, intent(in) :: lens(0:), n
        integer :: offs(16), s, l, left

        h%count = 0
        h%symbol = 0
        h%error = .false.
        if (n < 1 .or. n > size(lens)) then
            h%error = .true.
            return
        end if
        do s = 0, n - 1
            if (lens(s) < 0 .or. lens(s) > 15) then
                h%error = .true.
                return
            end if
            h%count(lens(s)) = h%count(lens(s)) + 1
        end do
        ! A canonical code may not use more code space than exists at any
        ! length. Incomplete trees are allowed, as they are by deflate.
        left = 1
        do l = 1, 15
            left = 2*left - h%count(l)
            if (left < 0) then
                h%error = .true.
                return
            end if
        end do
        offs(1) = 0
        do l = 1, 15
            offs(l + 1) = offs(l) + h%count(l)
        end do
        if (offs(16) > size(h%symbol)) then
            h%error = .true.
            return
        end if
        do s = 0, n - 1
            if (lens(s) /= 0) then
                h%symbol(offs(lens(s))) = s
                offs(lens(s)) = offs(lens(s)) + 1
            end if
        end do
    end subroutine build

    function decode(s, h) result(sym)
        type(bits_t), intent(inout) :: s
        type(huff_t), intent(in) :: h
        integer :: sym, code, first, idx, l, cnt, pos

        sym = 0
        if (s%error) return
        if (h%error) then
            s%error = .true.
            return
        end if
        code = 0
        first = 0
        idx = 0
        do l = 1, 15
            code = ior(code, getbits(s, 1))
            if (s%error) return
            cnt = h%count(l)
            if (code - cnt < first) then
                pos = idx + code - first
                if (pos < 0 .or. pos >= size(h%symbol)) then
                    s%error = .true.
                    return
                end if
                sym = h%symbol(pos)
                return
            end if
            idx = idx + cnt
            first = (first + cnt)*2
            code = code*2
        end do
        s%error = .true.
    end function decode

    subroutine codes(s, lc, dc, out, opos)
        type(bits_t), intent(inout) :: s
        type(huff_t), intent(in) :: lc, dc
        integer, intent(inout) :: out(:), opos
        integer :: sym, dsym, ln, dist, k

        do
            sym = decode(s, lc)
            if (s%error) return
            if (sym < 256) then
                if (opos >= size(out)) then
                    s%error = .true.
                    return
                end if
                opos = opos + 1
                out(opos) = sym
            else if (sym == 256) then
                return
            else
                if (sym < 257 .or. sym > 285) then
                    s%error = .true.
                    return
                end if
                sym = sym - 257
                ln = LBASE(sym) + getbits(s, LEXT(sym))
                dsym = decode(s, dc)
                if (s%error) return
                if (dsym < 0 .or. dsym > 29) then
                    s%error = .true.
                    return
                end if
                dist = DBASE(dsym) + getbits(s, DEXT(dsym))
                if (s%error) return
                if (ln < 3 .or. dist < 1 .or. dist > opos .or. opos + ln > size(out)) then
                    s%error = .true.
                    return
                end if
                do k = 1, ln
                    opos = opos + 1
                    out(opos) = out(opos - dist)
                end do
            end if
        end do
    end subroutine codes

    ! ------------------------------------------------------------------
    ! PNG filters and pixel conversion
    ! ------------------------------------------------------------------

    subroutine unfilter_row(filter, cur, prev, bpp, status)
        integer, intent(in) :: filter, bpp
        integer, intent(inout) :: cur(:), prev(:)
        type(status_t), intent(out) :: status
        integer :: i, a, b, c, v, pa, pb, pc

        status = status_t()
        if (filter < 0 .or. filter > 4) then
            call set_status(status, ERROR_IO, "PNG: invalid row filter")
            return
        end if
        do i = 1, size(cur)
            a = 0
            b = 0
            c = 0
            if (i > bpp) a = cur(i - bpp)
            b = prev(i)
            if (i > bpp) c = prev(i - bpp)
            v = cur(i)
            select case (filter)
            case (1)
                v = v + a
            case (2)
                v = v + b
            case (3)
                v = v + (a + b)/2
            case (4)
                pa = abs(b - c)
                pb = abs(a - c)
                pc = abs(a + b - 2*c)
                if (pa <= pb .and. pa <= pc) then
                    v = v + a
                else if (pb <= pc) then
                    v = v + b
                else
                    v = v + c
                end if
            end select
            cur(i) = iand(v, 255)
        end do
    end subroutine unfilter_row

    subroutine store_pixel(info, row, px, pixel, status)
        type(png_info_t), intent(in) :: info
        integer, intent(in) :: row(:), px
        real(dp), intent(out) :: pixel(4)
        type(status_t), intent(out) :: status
        integer :: samples(4), k, idx, max_sample
        real(dp) :: scale, gray, alpha

        status = status_t()
        pixel = 0.0_dp
        samples = 0
        max_sample = 2**info%depth - 1
        scale = 1.0_dp/real(max_sample, dp)
        do k = 1, info%channels
            samples(k) = sample_value(row, (px - 1)*info%channels + k, info%depth)
        end do

        select case (info%ctype)
        case (0)
            gray = real(samples(1), dp)*scale
            pixel(1:3) = gray
            pixel(4) = 1.0_dp
            if (info%have_trns) then
                if (samples(1) == info%trns_gray) pixel(4) = 0.0_dp
            end if
        case (2)
            pixel(1:3) = real(samples(1:3), dp)*scale
            pixel(4) = 1.0_dp
            if (info%have_trns) then
                if (all(samples(1:3) == info%trns_rgb)) pixel(4) = 0.0_dp
            end if
        case (3)
            idx = samples(1) + 1
            if (idx < 1 .or. idx > size(info%palette, 2)) then
                call set_status(status, ERROR_IO, "PNG: palette index is out of range")
                return
            end if
            pixel(1:3) = real(info%palette(:, idx), dp)/255.0_dp
            pixel(4) = 1.0_dp
            if (info%have_trns) then
                if (idx <= size(info%trns_alpha)) then
                    pixel(4) = real(info%trns_alpha(idx), dp)/255.0_dp
                end if
            end if
        case (4)
            gray = real(samples(1), dp)*scale
            alpha = real(samples(2), dp)*scale
            pixel(1:3) = gray
            pixel(4) = alpha
        case (6)
            pixel = real(samples, dp)*scale
        end select
    end subroutine store_pixel

    ! Samples at depths below eight are packed most-significant-bit first.
    integer function sample_value(row, idx, depth) result(v)
        integer, intent(in) :: row(:), idx, depth
        integer :: byte, offset, shift

        if (depth == 8) then
            v = row(idx)
        else if (depth == 16) then
            v = 256*row(2*idx - 1) + row(2*idx)
        else
            byte = ((idx - 1)*depth)/8 + 1
            offset = mod((idx - 1)*depth, 8)
            shift = 8 - depth - offset
            v = iand(ishft(row(byte), -shift), 2**depth - 1)
        end if
    end function sample_value

    ! ------------------------------------------------------------------
    ! Integer helpers. PNG's multibyte fields are big endian; CRC and
    ! Adler are kept unsigned in 64 bits so their high bit is unambiguous.
    ! ------------------------------------------------------------------

    integer(int64) function be32_64(b, i) result(v)
        integer, intent(in) :: b(:), i
        v = int(b(i), int64)*16777216_int64 + int(b(i + 1), int64)*65536_int64 + &
            int(b(i + 2), int64)*256_int64 + int(b(i + 3), int64)
    end function be32_64

    integer function be16(b, i) result(v)
        integer, intent(in) :: b(:), i
        v = 256*b(i) + b(i + 1)
    end function be16

    integer(int64) function crc32_u64(buf, n) result(c)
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
    end function crc32_u64

    integer(int64) function adler32_u64(buf, n) result(a)
        integer, intent(in) :: buf(:), n
        integer(int64) :: s1, s2
        integer :: i, iend

        s1 = 1_int64
        s2 = 0_int64
        i = 1
        do while (i <= n)
            iend = min(n, i + 2047)
            do while (i <= iend)
                s1 = s1 + int(buf(i), int64)
                s2 = s2 + s1
                i = i + 1
            end do
            s1 = mod(s1, 65521_int64)
            s2 = mod(s2, 65521_int64)
        end do
        a = s2*65536_int64 + s1
    end function adler32_u64

end module fplotlib_png
