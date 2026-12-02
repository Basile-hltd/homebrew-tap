class Or1kElfGcc < Formula
  desc "GCC and binutils cross-compiler for OpenRISC (or1k-elf), BFH/EPFL patched"
  homepage "https://github.com/EPFL-LAP/or1kToolchain"
  url "https://github.com/EPFL-LAP/or1kToolchain/archive/0e0d10e246ba3bb074b4409f534c4fca09e1f199.tar.gz"
  version "15.2.0"
  sha256 "ddefa96bae2d5fa0ccae32761de4390a536d83fed82d69455d393fba58fd758e"
  license "GPL-3.0-or-later"

  depends_on "gnu-sed" => :build
  depends_on "guile" => :build
  depends_on "gmp"
  depends_on "isl"
  depends_on "libmpc"
  depends_on "mpfr"
  depends_on "zstd"

  resource "binutils" do
    url "https://ftp.gnu.org/gnu/binutils/binutils-2.45.tar.bz2"
    sha256 "1393f90db70c2ebd785fb434d6127f8888c559d5eeb9c006c354b203bab3473e"
  end

  resource "gcc" do
    url "https://ftp.gnu.org/gnu/gcc/gcc-15.2.0/gcc-15.2.0.tar.xz"
    sha256 "438fd996826b0c82485a29da03a72d71d6e3541a83ec702df4271f6fe025d24e"
  end

  resource "cgen" do
    url "https://sourceware.org/git/cgen.git",
        revision: "360079deda913ae36d1c9c985aa505bf0fd49af0"
  end

  def install
    target = "or1k-elf"
    ENV.prepend_path "PATH", Formula["gnu-sed"].opt_libexec/"gnubin"

    # --- binutils (with CGEN regeneration of the or1k opcodes) ---
    resource("binutils").stage buildpath/"binutils-2.45"
    resource("cgen").stage buildpath/"cgen"
    system "patch", "-u", "binutils-2.45/cpu/or1korbis.cpu", "-i", "patch/or1korbis.patch"
    cp_r buildpath/"cgen", buildpath/"binutils-2.45"

    mkdir "build-binutils" do
      system "../binutils-2.45/configure", "--target=#{target}",
                                           "--prefix=#{prefix}",
                                           "--disable-werror",
                                           "--disable-nls"
      system "make", "all"
      system "make", "-C", "opcodes", "stamp-or1k"
      system "make", "all"
      system "make", "install"
    end

    # --- gcc ---
    resource("gcc").stage buildpath/"gcc-15.2.0"
    system "patch", "-u", "gcc-15.2.0/gcc/config/or1k/elf.h", "-i", "patch/gcc.patch"

    # The cross binutils just installed must be found by gcc's configure.
    ENV.prepend_path "PATH", bin

    mkdir "build-gcc" do
      system "../gcc-15.2.0/configure", "--target=#{target}",
                                        "--prefix=#{prefix}",
                                        "--with-gnu-as",
                                        "--with-gnu-ld",
                                        "--enable-languages=c",
                                        "--disable-libssp",
                                        "--disable-shared",
                                        "--disable-werror",
                                        "--disable-nls",
                                        "--with-gmp=#{Formula["gmp"].opt_prefix}",
                                        "--with-mpfr=#{Formula["mpfr"].opt_prefix}",
                                        "--with-mpc=#{Formula["libmpc"].opt_prefix}",
                                        "--with-isl=#{Formula["isl"].opt_prefix}",
                                        "--with-zstd=#{Formula["zstd"].opt_prefix}"
      system "make", "all"
      system "make", "install"
    end

    # Avoid file conflicts with other formulae (info index, libiberty, bfd/opcodes libs).
    rm_r info if info.exist?
    rm_r lib/"libiberty.a" if (lib/"libiberty.a").exist?
  end

  test do
    (testpath/"t.c").write "int main(void) { return 0; }\n"
    system bin/"or1k-elf-gcc", "-c", "t.c", "-o", "t.o"
    assert_match "or1k", shell_output("#{bin}/or1k-elf-objdump -f t.o")
  end
end
