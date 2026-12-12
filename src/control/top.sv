// top - pemilik: Raenaldi (RTL kontrol). Core portabel, tanpa kode vendor.
// Port sesuai usulan awal antarmuka top-level di docs/tubes-context.md bagian 2.
// Aritmetika mengikuti kontrak docs/tubes-context.md bagian 7 (src/cnn_params_pkg.sv).
//
// Protokol:
//   1. Pulsa start saat idle.
//   2. Kirim 64 piksel (baris demi baris, nilai 0..16) dengan pix_valid=1; pix_valid boleh jeda.
//   3. done=1 selama satu siklus. digit diperbarui di tepi clock akhir siklus done,
//      jadi baca digit SETELAH done (siklus berikutnya); nilainya bertahan sampai done berikutnya.
//   start diabaikan selama inferensi berjalan.
module top
    import cnn_params_pkg::*;
#(
    // Lebar akumulator (keputusan beku bagian 3).
    // shortcut: mac_int8 dan relu (Labiib) masih 24 bit tetap; ACC_W selain 24 butuh parameter sama di sana.
    parameter int ACC_W = 24
) (
    input  logic       clk,
    input  logic       rst,      // sinkron, aktif tinggi
    input  logic [7:0] pix_in,
    input  logic       pix_valid,
    input  logic       start,
    output logic [3:0] digit,
    output logic       done
);
    // sinyal kontrol
    logic       img_we, sel_fc, mac_en, mac_clr, pool_en, pool_clr, feat_we, am_en, am_clr;
    logic [5:0] img_waddr, pix_addr;
    logic [2:0] oy, ox;
    logic [3:0] k, j, j_prev, best_idx;

    // datapath
    logic signed [7:0]  img  [64];   // register gambar 64 x 8 bit
    logic signed [7:0]  feat [9];    // fitur hasil pool
    logic signed [7:0]  w_conv, w_fc, relu_q, pool_q, mac_a, mac_b;
    logic signed [ACC_W-1:0] bias_fc, mac_init, acc;

    ctrl_fsm u_ctrl (
        .clk, .rst, .start, .pix_valid,
        .img_we, .img_waddr, .oy, .ox, .k, .j,
        .sel_fc, .mac_en, .mac_clr, .pool_en, .pool_clr, .feat_we,
        .am_en, .am_clr, .done
    );

    // tulis-balik memakai indeks grup sebelumnya (ctrl_fsm menulis-balik di awal grup berikutnya);
    // j = 0 berarti hasil terakhir conv, jendela 8
    assign j_prev = (j == 4'd0) ? 4'd8 : j - 4'd1;

    always_ff @(posedge clk) begin
        if (img_we)  img[img_waddr] <= pix_in;
        if (feat_we) feat[j_prev]   <= pool_q;
    end

    conv3x3  u_conv (.oy, .ox, .k, .pix_addr, .w(w_conv));
    fc_layer #(.ACC_W(ACC_W)) u_fc (.j, .i(k), .w(w_fc), .bias(bias_fc));

    assign mac_a    = sel_fc ? feat[k] : img[pix_addr];
    assign mac_b    = sel_fc ? w_fc    : w_conv;
    assign mac_init = sel_fc ? bias_fc : ACC_W'(BC[0]);  // bias conv (F=1) / bias FC

    mac_int8   u_mac  (.clk, .rst, .en(mac_en), .clr(mac_clr), .init(mac_init),
                       .a(mac_a), .b(mac_b), .acc);
    relu       u_relu (.acc, .q(relu_q));
    maxpool2x2 u_pool (.clk, .rst, .en(pool_en), .clr(pool_clr), .din(relu_q), .dout(pool_q));
    argmax #(.ACC_W(ACC_W)) u_am (.clk, .rst, .en(am_en), .clr(am_clr), .score(acc), .idx(j_prev), .best_idx);

    // hasil ditahan agar stabil untuk tampilan
    always_ff @(posedge clk) begin
        if (rst)       digit <= '0;
        else if (done) digit <= best_idx;
    end
endmodule
