// ctrl_fsm - pemilik: Raenaldi (RTL kontrol). Port = USULAN, belum dibekukan.
// FSM + pencacah yang mengurutkan seluruh inferensi pada satu MAC serial.
// Hanya kontrol; tidak ada data piksel atau bobot yang lewat modul ini.
//
// Urutan konvolusi mengikuti jendela pool: untuk tiap jendela p (0..8) dihitung
// 4 output conv (q = 0..3, posisi dy=q[1], dx=q[0]), masing-masing 9 tap (k = 0..8).
// Dengan begitu max-pool berjalan tanpa buffer 6x6.
//
// Siklus per gambar setelah piksel terakhir (dari arsitektur, diukur di testbench):
//   conv : 9 jendela x (4 x (9 MAC + 1 tulis-pool) + 1 simpan fitur) = 369
//   FC   : 10 kelas x (9 MAC + 1 argmax)                            = 100
//   DONE : 1
module ctrl_fsm (
    input  logic       clk,
    input  logic       rst,
    input  logic       start,
    input  logic       pix_valid,
    // muat gambar
    output logic       img_we,
    output logic [5:0] img_waddr,
    // alamat conv
    output logic [2:0] oy,
    output logic [2:0] ox,
    output logic [3:0] k,        // tap conv (0..8), juga indeks fitur FC i (0..8)
    output logic [3:0] j,        // jendela pool p (0..8), juga kelas FC (0..9)
    // MAC
    output logic       sel_fc,   // 0: operand conv, 1: operand FC
    output logic       mac_en,
    output logic       mac_clr,
    // max-pool dan penyimpanan fitur
    output logic       pool_en,
    output logic       pool_clr,
    output logic       feat_we,
    // argmax
    output logic       am_en,
    output logic       am_clr,
    output logic       done
);
    typedef enum logic [2:0] {
        S_IDLE,     // tunggu start
        S_LOAD,     // terima 64 piksel (pix_valid)
        S_CONV,     // 9 MAC satu output conv
        S_CONV_WB,  // ReLU -> max-pool
        S_POOL_WB,  // simpan hasil pool ke feat[p]
        S_FC,       // 9 MAC satu skor kelas
        S_FC_WB,    // skor -> argmax
        S_DONE      // pulsa done satu siklus
    } state_t;

    state_t     state, state_n;
    logic [5:0] pix_cnt;
    logic [3:0] cnt_k;   // k (conv) / i (FC)
    logic [3:0] cnt_o;   // p (jendela pool) / j (kelas)
    logic [1:0] cnt_q;   // posisi dalam jendela pool
    logic [1:0] py, px;

    // ---------------- register state dan pencacah ----------------
    always_ff @(posedge clk) begin
        if (rst) begin
            state   <= S_IDLE;
            pix_cnt <= '0;
            cnt_k   <= '0;
            cnt_o   <= '0;
            cnt_q   <= '0;
        end else begin
            state <= state_n;
            case (state)
                S_IDLE: begin
                    pix_cnt <= '0;
                    cnt_k   <= '0;
                    cnt_o   <= '0;
                    cnt_q   <= '0;
                end
                S_LOAD:    if (pix_valid) pix_cnt <= pix_cnt + 6'd1;
                S_CONV,
                S_FC:      cnt_k <= (cnt_k == 4'd8) ? 4'd0 : cnt_k + 4'd1;
                S_CONV_WB: cnt_q <= cnt_q + 2'd1;  // 3 -> 0 dengan sendirinya
                S_POOL_WB: cnt_o <= (cnt_o == 4'd8) ? 4'd0 : cnt_o + 4'd1;
                S_FC_WB:   cnt_o <= cnt_o + 4'd1;
                default: ;
            endcase
        end
    end

    // ---------------- logika state berikutnya ----------------
    always_comb begin
        state_n = state;
        case (state)
            S_IDLE:    if (start) state_n = S_LOAD;
            S_LOAD:    if (pix_valid && pix_cnt == 6'd63) state_n = S_CONV;
            S_CONV:    if (cnt_k == 4'd8) state_n = S_CONV_WB;
            S_CONV_WB: if (cnt_q == 2'd3) state_n = S_POOL_WB;
                       else               state_n = S_CONV;
            S_POOL_WB: if (cnt_o == 4'd8) state_n = S_FC;
                       else               state_n = S_CONV;
            S_FC:      if (cnt_k == 4'd8) state_n = S_FC_WB;
            S_FC_WB:   if (cnt_o == 4'd9) state_n = S_DONE;
                       else               state_n = S_FC;
            S_DONE:    state_n = S_IDLE;
            default:   state_n = S_IDLE;
        endcase
    end

    // ---------------- keluaran kontrol ----------------
    // posisi output conv: oy = 2*py + dy, ox = 2*px + dx, dengan p = 3*py + px
    always_comb begin
        case (cnt_o)
            4'd0, 4'd1, 4'd2: py = 2'd0;
            4'd3, 4'd4, 4'd5: py = 2'd1;
            default:          py = 2'd2;
        endcase
        case (cnt_o)
            4'd0, 4'd3, 4'd6: px = 2'd0;
            4'd1, 4'd4, 4'd7: px = 2'd1;
            default:          px = 2'd2;
        endcase
    end

    assign oy        = {py, cnt_q[1]};
    assign ox        = {px, cnt_q[0]};
    assign k         = cnt_k;
    assign j         = cnt_o;
    assign img_waddr = pix_cnt;
    assign img_we    = (state == S_LOAD) && pix_valid;
    assign sel_fc    = (state == S_FC);
    assign mac_en    = (state == S_CONV) || (state == S_FC);
    assign mac_clr   = (cnt_k == 4'd0);
    assign pool_en   = (state == S_CONV_WB);
    assign pool_clr  = (cnt_q == 2'd0);
    assign feat_we   = (state == S_POOL_WB);
    assign am_en     = (state == S_FC_WB);
    assign am_clr    = (cnt_o == 4'd0);
    assign done      = (state == S_DONE);
endmodule
