// fpga_top - pemilik: Raenaldi. Wrapper FPGA untuk demo di emulator DESim (papan DE1-SoC).
// Semua hal khusus papan ada di sini; core (src/top.sv) tetap bebas kode vendor.
// Wrapper ini juga tidak memakai PLL atau primitive vendor: DESim cukup dengan CLOCK_50.
//
// Pemakaian di DESim:
//   KEY[0]   : reset (aktif rendah, ditekan = reset)
//   SW[3:0]  : pilih gambar demo 0..9 (gambar d berisi tulisan tangan digit d; >9 dianggap 9)
//   KEY[1]   : tekan untuk menjalankan inferensi pada gambar terpilih
//   HEX0     : digit hasil akselerator ('-' sebelum inferensi pertama)
//   HEX2     : label benar gambar terpilih
//   LEDR[0]  : hasil valid, LEDR[1]: hasil = label, LEDR[9]: sedang bekerja
// Segmen HEX aktif rendah, urutan bit {g,f,e,d,c,b,a} (konvensi DESim/DE1-SoC).
module fpga_top (
    input  logic       CLOCK_50,
    /* verilator lint_off UNUSEDSIGNAL */  // KEY[3:2] dan SW[9:4] ada di papan tetapi tidak dipakai demo
    input  logic [3:0] KEY,
    input  logic [9:0] SW,
    /* verilator lint_on UNUSEDSIGNAL */
    output logic [6:0] HEX0,
    output logic [6:0] HEX1,
    output logic [6:0] HEX2,
    output logic [6:0] HEX3,
    output logic [6:0] HEX4,
    output logic [6:0] HEX5,
    output logic [9:0] LEDR
);
    // ---------------- sinkronisasi tombol ----------------
    logic [1:0] rst_sync, go_sync;
    logic       go_prev, rst, go;

    always_ff @(posedge CLOCK_50) begin
        rst_sync <= {rst_sync[0], ~KEY[0]};
        go_sync  <= {go_sync[0],  ~KEY[1]};
        go_prev  <= go_sync[1];
    end
    assign rst = rst_sync[1];
    assign go  = go_sync[1] & ~go_prev;  // satu pulsa saat KEY[1] ditekan

    // ---------------- pengirim piksel dari ROM demo ----------------
    typedef enum logic [1:0] {W_IDLE, W_START, W_STREAM, W_WAIT} wstate_t;
    wstate_t    ws;
    logic [3:0] img_sel;
    logic [5:0] pcnt;
    logic [7:0] pix_rom;
    logic       start, pix_valid, done, hasil_valid;
    logic [3:0] digit;

    always_ff @(posedge CLOCK_50) begin
        if (rst) begin
            ws          <= W_IDLE;
            img_sel     <= '0;
            pcnt        <= '0;
            hasil_valid <= 1'b0;
        end else begin
            case (ws)
                W_IDLE: if (go) begin
                    img_sel <= (SW[3:0] > 4'd9) ? 4'd9 : SW[3:0];
                    pcnt    <= '0;
                    ws      <= W_START;
                end
                W_START:  ws <= W_STREAM;
                W_STREAM: begin
                    pcnt <= pcnt + 6'd1;
                    if (pcnt == 6'd63) ws <= W_WAIT;
                end
                W_WAIT: if (done) begin
                    hasil_valid <= 1'b1;
                    ws          <= W_IDLE;
                end
                default: ws <= W_IDLE;
            endcase
        end
    end

    always_comb begin
        case ({img_sel, pcnt})
`include "demo_rom.svh"
        endcase
    end

    assign start     = (ws == W_START);
    assign pix_valid = (ws == W_STREAM);

    top u_core (
        .clk(CLOCK_50), .rst, .pix_in(pix_rom), .pix_valid, .start, .digit, .done
    );

    // ---------------- tampilan ----------------
    function automatic logic [6:0] seg7(input logic [3:0] d);
        case (d)
            4'd0: seg7 = 7'b1000000;
            4'd1: seg7 = 7'b1111001;
            4'd2: seg7 = 7'b0100100;
            4'd3: seg7 = 7'b0110000;
            4'd4: seg7 = 7'b0011001;
            4'd5: seg7 = 7'b0010010;
            4'd6: seg7 = 7'b0000010;
            4'd7: seg7 = 7'b1111000;
            4'd8: seg7 = 7'b0000000;
            4'd9: seg7 = 7'b0010000;
            default: seg7 = 7'b1111111;
        endcase
    endfunction

    localparam logic [6:0] SEG_MINUS = 7'b0111111;
    localparam logic [6:0] SEG_OFF   = 7'b1111111;

    assign HEX0 = hasil_valid ? seg7(digit) : SEG_MINUS;
    assign HEX1 = SEG_OFF;
    assign HEX2 = seg7(img_sel);
    assign HEX3 = SEG_OFF;
    assign HEX4 = SEG_OFF;
    assign HEX5 = SEG_OFF;
    assign LEDR = {ws != W_IDLE, 7'b0, hasil_valid && (digit == img_sel), hasil_valid};
endmodule
