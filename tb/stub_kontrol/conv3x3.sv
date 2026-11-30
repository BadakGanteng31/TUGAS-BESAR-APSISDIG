// STUB SEMENTARA - modul milik Labiib (RTL datapath). Ganti dengan versi resmi.
// Dibuat Raenaldi hanya untuk menguji modul kontrol (tb/run_dev.sh). Bukan bagian desain,
// jangan dikumpulkan. Port = USULAN, belum dibekukan; lihat docs/antarmuka_kontrol.md bagian 3.3.
// Generator alamat + ROM bobot conv 3x3 (1 filter, valid, stride 1).
// Untuk output (oy,ox) dan tap k = ky*3+kx: pix_addr = (oy+ky)*8 + (ox+kx).
module conv3x3
    import cnn_params_pkg::*;
(
    input  logic [2:0]        oy,   // 0..5
    input  logic [2:0]        ox,   // 0..5
    input  logic [3:0]        k,    // 0..8
    output logic [5:0]        pix_addr,
    output logic signed [7:0] w
);
    logic [1:0] ky, kx;
    logic [2:0] row, col;

    always_comb begin
        case (k)
            4'd0, 4'd1, 4'd2: ky = 2'd0;
            4'd3, 4'd4, 4'd5: ky = 2'd1;
            default:          ky = 2'd2;
        endcase
        case (k)
            4'd0, 4'd3, 4'd6: kx = 2'd0;
            4'd1, 4'd4, 4'd7: kx = 2'd1;
            default:          kx = 2'd2;
        endcase
        row = oy + {1'b0, ky};
        col = ox + {1'b0, kx};
        pix_addr = {row, col};
    end

    assign w = WC[0][k];  // F=1
endmodule
