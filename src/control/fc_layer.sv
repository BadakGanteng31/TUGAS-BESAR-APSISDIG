// fc_layer - pemilik: Raenaldi (RTL kontrol). Port = USULAN, belum dibekukan.
// ROM bobot dan bias lapisan fully-connected 9 -> 10 (INT8, bias 24 bit).
// Perkalian-akumulasi memakai mac_int8 bersama; modul ini hanya menyediakan
// w = WF[i][j] dan bias = BF[j] dari src/cnn_params_pkg.sv (dibangkitkan tb/export_vectors.py).
module fc_layer
    import cnn_params_pkg::*;
#(
    parameter int ACC_W = 24   // lebar akumulator (keputusan beku bagian 3)
) (
    input  logic [3:0]               j,     // kelas 0..9
    input  logic [3:0]               i,     // fitur 0..8 (= posisi pool pi*3+pj, F=1)
    output logic signed [7:0]        w,
    output logic signed [ACC_W-1:0]  bias
);
    assign w    = WF[i][j];
    assign bias = ACC_W'(BF[j]);   // BF di paket 24 bit; aman selama |bias| muat ACC_W bit
endmodule
