// File ini DIHASILKAN oleh tb/export_vectors.py. Jangan diedit tangan.
// Model: 1 filter conv 3x3, INT8. Lihat tb/quantize_int8.py untuk aturan aritmetika.
package cnn_params_pkg;
  localparam int NUM_FILTERS = 1;
  localparam int FC_IN       = 9;  // 3x3 posisi pool x NUM_FILTERS
  localparam int SHIFT       = 6;  // requantize: geser kanan, lalu saturasi atas di 127

  // Bobot conv: WC[ch][ky*3+kx]
  localparam logic signed [7:0] WC [NUM_FILTERS][9] = '{
    '{-75, -127, -64, 45, -60, -18, 94, 91, 92}
  };

  // Bias conv (domain akumulator)
  localparam logic signed [23:0] BC [NUM_FILTERS] = '{750};

  // Bobot FC: WF[idx][kelas], idx = (pi*3+pj)*NUM_FILTERS+ch
  localparam logic signed [7:0] WF [FC_IN][10] = '{
    '{50, -11, -60, -106, 65, -68, -55, -14, -30, 4},
    '{-60, 51, -53, -75, 1, 60, 44, -39, 40, 45},
    '{71, -5, -18, -33, 66, -68, -24, 9, 23, 11},
    '{-39, 23, 63, 16, 50, -63, -16, 85, 24, -38},
    '{-16, -87, -47, -47, 41, 34, 31, 50, 7, -5},
    '{-78, 12, -68, 85, -12, 77, 88, -46, -17, -71},
    '{-127, -34, 82, 107, -37, 110, -114, 91, -3, 59},
    '{105, -83, 27, 35, -19, 15, 39, -85, -4, 62},
    '{-57, 115, 124, -6, -101, -58, 0, -87, 47, -24}
  };

  // Bias FC
  localparam logic signed [23:0] BF [10] = '{131, 1026, -1969, -134, -1379, -889, -1275, 1611, 404, -258};
endpackage
