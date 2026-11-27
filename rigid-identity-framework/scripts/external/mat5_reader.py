#!/usr/bin/env python3
"""Minimal pure-Python + NumPy MATLAB Level 5 (.mat) reader (stdlib + numpy only).

Supports standard MATLAB 5.0 MAT-files (magic 'IM' little-endian or 'MI' big-endian)
containing miMATRIX and miCOMPRESSED numeric 2D/ND real arrays. Portable and zero-dependency.
"""

from __future__ import annotations

import struct
import zlib
from pathlib import Path
from typing import Any

import numpy as np

# MATLAB Level 5 data types
MI_INT8 = 1
MI_UINT8 = 2
MI_INT16 = 3
MI_UINT16 = 4
MI_INT32 = 5
MI_UINT32 = 6
MI_SINGLE = 7
MI_DOUBLE = 9
MI_INT64 = 12
MI_UINT64 = 13
MI_MATRIX = 14
MI_COMPRESSED = 15
MI_UTF8 = 16

DTYPE_MAP = {
    MI_INT8: "i1",
    MI_UINT8: "u1",
    MI_INT16: "i2",
    MI_UINT16: "u2",
    MI_INT32: "i4",
    MI_UINT32: "u4",
    MI_SINGLE: "f4",
    MI_DOUBLE: "f8",
    MI_INT64: "i8",
    MI_UINT64: "u8",
}


def _read_element(buf: bytes, offset: int, endian: str) -> tuple[int, bytes, int]:
    """Read one Level 5 data element (normal or small-data-element format)."""
    first_u32 = struct.unpack_from(endian + "I", buf, offset)[0]
    upper16 = (first_u32 >> 16) & 0xFFFF
    if upper16 != 0:
        # Small data element format: 2-byte num_bytes, 2-byte dtype, 4 bytes payload
        dtype = first_u32 & 0xFFFF
        nbytes = upper16
        data = buf[offset + 4 : offset + 4 + nbytes]
        return dtype, data, offset + 8
    dtype, nbytes = struct.unpack_from(endian + "II", buf, offset)
    data = buf[offset + 8 : offset + 8 + nbytes]
    padded = (nbytes + 7) & ~7
    return dtype, data, offset + 8 + padded


def _parse_matrix(payload: bytes, endian: str) -> tuple[str, Any]:
    pos = 0
    # 1. Array Flags (2 x uint32)
    _, flags_raw, pos = _read_element(payload, pos, endian)
    flags0 = struct.unpack_from(endian + "I", flags_raw, 0)[0]
    mx_class = flags0 & 0xFF
    is_complex = bool(flags0 & 0x0800)
    # 2. Dimensions Array (int32)
    _, dims_raw, pos = _read_element(payload, pos, endian)
    n_dims = len(dims_raw) // 4
    dims = struct.unpack_from(endian + f"{n_dims}i", dims_raw, 0)
    # 3. Array Name
    _, name_raw, pos = _read_element(payload, pos, endian)
    name = name_raw.decode("utf-8", errors="replace").rstrip("\x00")

    # Supported numeric classes: double(6), single(7), int8..uint64(8..15), char(4)
    if mx_class == 4:  # mxCHAR_CLASS
        _, pr_raw, pos = _read_element(payload, pos, endian)
        return name, pr_raw.decode("utf-8", errors="replace")
    if mx_class not in (6, 7, 8, 9, 10, 11, 12, 13, 14, 15):
        return name, {"unsupported_mx_class": mx_class, "dims": dims}

    pr_dtype, pr_raw, pos = _read_element(payload, pos, endian)
    dt = np.dtype(endian + DTYPE_MAP[pr_dtype])
    arr = np.frombuffer(pr_raw, dtype=dt).copy()
    if is_complex:
        pi_dtype, pi_raw, pos = _read_element(payload, pos, endian)
        dt_i = np.dtype(endian + DTYPE_MAP[pi_dtype])
        imag = np.frombuffer(pi_raw, dtype=dt_i).copy()
        arr = arr.astype(np.float64) + 1j * imag.astype(np.float64)
    # MATLAB stores arrays in Fortran (column-major) order
    arr = arr.reshape(dims, order="F")
    return name, arr


def load_mat5(path: Path | str) -> dict[str, Any]:
    """Load top-level numeric arrays from a MATLAB Level 5 .mat file."""
    raw = Path(path).read_bytes()
    if len(raw) < 128:
        raise ValueError("File too short to be a MATLAB Level 5 MAT-file")
    magic = raw[126:128]
    if magic == b"IM":
        endian = "<"
    elif magic == b"MI":
        endian = ">"
    else:
        raise ValueError(f"Unsupported MAT-file endian indicator: {magic!r}")

    out: dict[str, Any] = {}
    pos = 128
    total = len(raw)
    while pos + 8 <= total:
        dtype, nbytes = struct.unpack_from(endian + "II", raw, pos)
        payload = raw[pos + 8 : pos + 8 + nbytes]
        if dtype == MI_COMPRESSED:
            pos += 8 + nbytes
            uncompressed = zlib.decompress(payload)
            inner_type, inner_data, _ = _read_element(uncompressed, 0, endian)
            if inner_type == MI_MATRIX:
                name, val = _parse_matrix(inner_data, endian)
                out[name] = val
        elif dtype == MI_MATRIX:
            padded = (nbytes + 7) & ~7
            pos += 8 + padded
            name, val = _parse_matrix(payload, endian)
            out[name] = val
        else:
            padded = (nbytes + 7) & ~7
            pos += 8 + padded
    return out
