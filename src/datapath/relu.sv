// relu - ReLU + requantisasi (modul Labiib, datapath), kombinasional.
//   q = min(127, max(0, acc) >>> SHIFT)
// Requant sebelum max-pool setara dengan pool lalu requant (fungsi monoton).
// Default ACC_W = 24 (keputusan beku bagian 3). Syarat: ACC_W >= 9.
module relu
    import cnn_params_pkg::SHIFT;
#(
    parameter int ACC_W = 24
) (
    input  logic signed [ACC_W-1:0] acc,
    output logic signed [7:0]       q
);
    logic signed [ACC_W-1:0] geser;
    assign geser = acc >>> SHIFT;

    always_comb begin
        if (acc[ACC_W-1])              q = 8'sd0;      // negatif -> 0 (ReLU)
        else if (geser > ACC_W'(127))  q = 8'sd127;    // saturasi atas
        else                           q = geser[7:0];
    end
endmodule
