// ctrl_fsm - pemilik: Raenaldi (RTL kontrol). Port sesuai docs/tubes-context.md bagian 10.
// FSM + pencacah yang mengurutkan seluruh inferensi pada satu MAC serial.
// Hanya kontrol; tidak ada data piksel atau bobot yang lewat modul ini.
//
// Urutan konvolusi mengikuti jendela pool: untuk tiap jendela p (0..8) dihitung
// 4 output conv (q = 0..3, posisi dy=q[1], dx=q[0]), masing-masing 9 tap (k = 0..8).
// Dengan begitu max-pool berjalan tanpa buffer 6x6.
//
// MAC tidak pernah menganggur: hasil satu grup 9 MAC ditulis-balik pada siklus k=0
// grup berikutnya, saat acc masih memegang jumlah lama (mac_clr baru menimpanya di
// tepi clock akhir siklus itu). Indeks hasil yang ditulis-balik = indeks sebelumnya,
// dihitung di top (j_prev).
//   - hasil conv (p,q) -> max-pool pada k=0 grup berikutnya (pool_clr bila q=0)
//   - hasil pool jendela p -> feat[p] pada k=1 grup (p+1,0), atau grup FC 0 untuk p=8
//   - skor FC kelas j -> argmax pada k=0 grup FC j+1, atau di S_DRAIN untuk j=9
//
// Siklus per gambar setelah piksel terakhir (dari arsitektur, diukur di testbench):
//   conv  : 36 output x 9 MAC = 324
//   FC    : 10 kelas  x 9 MAC =  90
//   DRAIN : skor kelas 9 -> argmax = 1
//   DONE  : 1
//   total 416 (versi sebelumnya 470: 55 siklus tulis-balik terpisah).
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
    output logic [3:0] j,        // jendela pool p (0..8), juga kelas FC (0..9; 10 di S_DRAIN)
    // MAC
    output logic       sel_fc,   // 0: operand conv, 1: operand FC
    output logic       mac_en,
    output logic       mac_clr,
    // max-pool dan penyimpanan fitur (indeks tulis = j_prev di top)
    output logic       pool_en,
    output logic       pool_clr,
    output logic       feat_we,
    // argmax (indeks skor = j_prev di top)
    output logic       am_en,
    output logic       am_clr,
    output logic       done
);
    typedef enum logic [2:0] {
        S_IDLE,     // tunggu start
        S_LOAD,     // terima 64 piksel (pix_valid)
        S_CONV,     // 36 x 9 MAC conv; tulis-balik hasil sebelumnya ke pool/feat
        S_FC,       // 10 x 9 MAC FC; tulis-balik hasil sebelumnya ke pool/feat/argmax
        S_DRAIN,    // skor kelas 9 -> argmax
        S_DONE      // pulsa done satu siklus
    } state_t;

    state_t     state, state_n;
    logic [5:0] pix_cnt;
    logic [3:0] cnt_k;   // k (conv) / i (FC)
    logic [3:0] cnt_o;   // p (jendela pool) / j (kelas)
    logic [1:0] cnt_q;   // posisi dalam jendela pool
    logic [1:0] py, px;
    logic       k_last, k0, k1, in_conv, in_fc, grup_awal;

    assign k_last    = (cnt_k == 4'd8);
    assign k0        = (cnt_k == 4'd0);
    assign k1        = (cnt_k == 4'd1);
    assign in_conv   = (state == S_CONV);
    assign in_fc     = (state == S_FC);
    assign grup_awal = (cnt_o == 4'd0) && (cnt_q == 2'd0);  // belum ada hasil sebelumnya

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
                S_LOAD: if (pix_valid) pix_cnt <= pix_cnt + 6'd1;
                S_CONV: begin
                    cnt_k <= k_last ? 4'd0 : cnt_k + 4'd1;
                    if (k_last) begin
                        cnt_q <= cnt_q + 2'd1;  // 3 -> 0 dengan sendirinya
                        if (cnt_q == 2'd3) cnt_o <= (cnt_o == 4'd8) ? 4'd0 : cnt_o + 4'd1;
                    end
                end
                S_FC: begin
                    cnt_k <= k_last ? 4'd0 : cnt_k + 4'd1;
                    if (k_last) cnt_o <= cnt_o + 4'd1;  // 9 -> 10 saat masuk S_DRAIN
                end
                default: ;
            endcase
        end
    end

    // ---------------- logika state berikutnya ----------------
    always_comb begin
        state_n = state;
        case (state)
            S_IDLE:  if (start) state_n = S_LOAD;
            S_LOAD:  if (pix_valid && pix_cnt == 6'd63) state_n = S_CONV;
            S_CONV:  if (k_last && cnt_q == 2'd3 && cnt_o == 4'd8) state_n = S_FC;
            S_FC:    if (k_last && cnt_o == 4'd9) state_n = S_DRAIN;
            S_DRAIN: state_n = S_DONE;
            S_DONE:  state_n = S_IDLE;
            default: state_n = S_IDLE;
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
    assign sel_fc    = in_fc;
    assign mac_en    = in_conv || in_fc;
    assign mac_clr   = k0;
    // hasil conv sebelumnya -> pool: tiap awal grup conv kecuali yang pertama, dan awal grup FC 0
    assign pool_en   = k0 && ((in_conv && !grup_awal) || (in_fc && cnt_o == 4'd0));
    assign pool_clr  = in_conv && (cnt_q == 2'd1);  // hasil yang masuk adalah q = 0
    // jendela sebelumnya selesai -> feat: k=1 grup (p,0) dengan p >= 1, dan k=1 grup FC 0
    assign feat_we   = k1 && ((in_conv && cnt_q == 2'd0 && cnt_o != 4'd0) || (in_fc && cnt_o == 4'd0));
    // skor kelas sebelumnya -> argmax: awal grup FC 1..9, lalu S_DRAIN untuk kelas 9
    assign am_en     = (in_fc && k0 && cnt_o != 4'd0) || (state == S_DRAIN);
    assign am_clr    = (cnt_o == 4'd1);             // skor yang masuk adalah kelas 0
    assign done      = (state == S_DONE);
endmodule
