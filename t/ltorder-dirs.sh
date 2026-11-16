#!/bin/sh
# Copyright (C) 2026 Free Software Foundation, Inc.
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation; either version 2, or (at your option)
# any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

# Libtool libraries and programs installed in one directory must be
# installed after the libtool libraries, installed in another directory
# of the same Makefile, that they link against: libtool relinks them
# against the installed copies.  Otherwise "make -j install" fails at
# random.  See automake bug#7328 and Debian bug#704225.

required='cc libtoolize'
. test-init.sh

cat >>configure.ac <<'END'
AC_PROG_CC
AM_PROG_AR
LT_INIT
AC_OUTPUT
END

cat >Makefile.am <<'END'
myextdir = $(libdir)/ext
pkglib_LTLIBRARIES = libbase.la
myext_LTLIBRARIES = ext.la
ext_la_LDFLAGS = -module
ext_la_LIBADD = $(top_builddir)/libbase.la
nobase_bin_PROGRAMS = p
p_LDADD = ./libbase.la
lib_LTLIBRARIES = libmain.la
libmain_la_LIBADD = $(builddir)/libbase.la
END

echo 'int base () { return 0; }' >libbase.c
echo 'extern int base (); int ext () { return base (); }' >ext.c
echo 'extern int base (); int mainlib () { return base (); }' >libmain.c
echo 'extern int base (); int main () { return base (); }' >p.c

libtoolize
$ACLOCAL
$AUTOCONF
$AUTOMAKE --add-missing

# The ordering is derived from _LIBADD and _LDADD.
grep '^install-myextLTLIBRARIES:.* install-pkglibLTLIBRARIES' Makefile.in
grep '^install-nobase_binPROGRAMS:.* install-pkglibLTLIBRARIES' Makefile.in
grep '^install-libLTLIBRARIES:.* install-pkglibLTLIBRARIES' Makefile.in
# The traditional "lib_LTLIBRARIES first" rule must not create a cycle,
# and must use the real names of the install targets.
grep '^install-pkglibLTLIBRARIES:.* install-libLTLIBRARIES' Makefile.in && exit 1
grep '^install-nobase_binPROGRAMS:.* install-libLTLIBRARIES' Makefile.in
grep '^install-nobasebin' Makefile.in && exit 1
$EGREP '^install-(EXTRA|check|noinst)' Makefile.in && exit 1

./configure --prefix="$(pwd)/inst"

# XXX: This is a workaround for a purity mechanism implemented by GNU Guix.
# For more details see
# <https://www.gnu.org/s/guix/manual/html_node/Application-Setup.html#index-ld_002dwrapper>.
GUIX_LD_WRAPPER_ALLOW_IMPURITIES=1
export GUIX_LD_WRAPPER_ALLOW_IMPURITIES

$MAKE

# Installing only the dependent library must install its dependency
# first.  This is deterministic, unlike a "make -j install".
run_make -E install-myextLTLIBRARIES
grep 'has not been installed' stderr && exit 1
test -f inst/lib/ext/ext.la
test -f inst/lib/$me/libbase.la
rm -rf inst

run_make -E install
grep 'has not been installed' stderr && exit 1

$MAKE uninstall
test $(find inst -type f -print | wc -l) -eq 0

:
