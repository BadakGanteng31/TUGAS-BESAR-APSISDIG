// tb_fpga_top_dev - testbench pengembang (Raenaldi) untuk wrapper fpga_top.
// Meniru cara pakai di DESim: KEY aktif rendah, SW pilih gambar, baca HEX0 dan LEDR.
// Self-checking terhadap fpga/gen/demo_pred.mem (prediksi model untuk 10 gambar demo).
`timescale 1ns/1ns
module tb_fpga_top_dev;
    logic       CLOCK_50 = 0;
    logic [3:0] KEY = 4'b1111;
    logic [9:0] SW  = '0;
    logic [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    logic [9:0] LEDR;

    fpga_top dut (.CLOCK_50, .KEY, .SW, .HEX0, .HEX1, .HEX2, .HEX3, .HEX4, .HEX5, .LEDR);

    always #10 CLOCK_50 = ~CLOCK_50;  // 50 MHz seperti tb.v DESim

    logic [3:0] pred [10];
    logic [6:0] seg  [10] = '{7'b1000000, 7'b1111001, 7'b0100100, 7'b0110000, 7'b0011001,
                              7'b0010010, 7'b0000010, 7'b1111000, 7'b0000000, 7'b0010000};
    int errors = 0, benar = 0;

    task automatic tekan(input int k);
        KEY[k] = 1'b0;
        repeat (5) @(posedge CLOCK_50);
        KEY[k] = 1'b1;
        repeat (5) @(posedge CLOCK_50);
    endtask

    initial begin
        $readmemh("fpga/gen/demo_pred.mem", pred);
        $dumpfile("fpga/tb_fpga_top_dev.vcd");
        $dumpvars(0, tb_fpga_top_dev);

        tekan(0);  // reset
        if (HEX0 !== 7'b0111111 || LEDR[0] !== 1'b0) begin
            $display("FAIL: setelah reset HEX0 harus '-' dan LEDR[0]=0");
            errors++;
        end

        for (int g = 0; g < 10; g++) begin
            SW = 10'(g);
            tekan(1);
            wait (LEDR[9] == 1'b0);
            repeat (2) @(posedge CLOCK_50);
            if (HEX0 !== seg[pred[g]] || HEX2 !== seg[g] || LEDR[0] !== 1'b1 ||
                LEDR[1] !== (pred[g] == 4'(g))) begin
                $display("FAIL gambar %0d: HEX0=%b (harus %b) HEX2=%b LEDR=%b",
                         g, HEX0, seg[pred[g]], HEX2, LEDR);
                errors++;
            end
            if (LEDR[1]) benar++;
            if (g == 0) $dumpoff;
        end

        $display("demo: %0d/10 gambar diklasifikasi benar", benar);
        if (errors == 0) $display("PASS");
        else             $display("FAIL (%0d kesalahan)", errors);
        $finish;
    end

    initial begin
        #10_000_000;
        $display("FAIL: timeout");
        $finish;
    end
endmodule
