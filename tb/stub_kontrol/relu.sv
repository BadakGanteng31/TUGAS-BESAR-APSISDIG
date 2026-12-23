// STUB SEMENTARA - modul milik Labiib (RTL datapath). Ganti dengan versi resmi.
// Dibuat Raenaldi hanya untuk menguji modul kontrol (tb/run_dev.sh). Bukan bagian desain,
// jangan dikumpulkan. Port = USULAN, belum dibekukan; lihat docs/antarmuka_kontrol.md bagian 3.3.
// ReLU + requantisasi: q = min(127, max(0, acc) >>> SHIFT).
// Requant sebelum max-pool memberi hasil sama dengan kontrak (pool lalu requant)
// karena fungsi ini monoton tidak turun.
module relu
    import cnn_params_pkg::*;
#(
    parameter int ACC_W = 24
) (
    input  logic signed [ACC_W-1:0] acc,
    output logic signed [7:0]  q
);
    logic signed [ACC_W-1:0] geser;
    assign geser = acc >>> SHIFT;

    always_comb begin
        if (acc[ACC_W-1])                 q = 8'sd0;
        else if (geser > ACC_W'(127))   q = 8'sd127;
        else                         q = geser[7:0];
    end
endmodule
