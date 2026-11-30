// argmax - pemilik: Raenaldi (RTL kontrol). Port = USULAN, belum dibekukan.
// Argmax berjalan atas 10 skor yang datang berurutan.
//   en=1, clr=1 : simpan skor pertama
//   en=1, clr=0 : ganti hanya bila score > best_score (seri -> indeks terkecil menang)
module argmax (
    input  logic               clk,
    input  logic               rst,
    input  logic               en,
    input  logic               clr,
    input  logic signed [23:0] score,
    input  logic [3:0]         idx,
    output logic [3:0]         best_idx
);
    logic signed [23:0] best_score;

    always_ff @(posedge clk) begin
        if (rst) begin
            best_score <= '0;
            best_idx   <= '0;
        end else if (en && (clr || score > best_score)) begin
            best_score <= score;
            best_idx   <= idx;
        end
    end
endmodule
