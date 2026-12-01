// relu - ReLU + requantisasi (modul Labiib, datapath), kombinasional.
//   q = min(127, max(0, acc) >>> SHIFT)
// Requant sebelum max-pool setara dengan pool lalu requant (fungsi monoton).
module relu
    import cnn_params_pkg::SHIFT;
(
    input  logic signed [23:0] acc,
    output logic signed [7:0]  q
);
    logic signed [23:0] geser;
    assign geser = acc >>> SHIFT;

    always_comb begin
        if (acc[23])                q = 8'sd0;      // negatif -> 0 (ReLU)
        else if (geser > 24'sd127)  q = 8'sd127;    // saturasi atas
        else                        q = geser[7:0];
    end
endmodule
