// Testbench self-checking untuk maxpool2x2 (berjalan): empat masukan berurutan per jendela.
//   masukan 1: en=1 clr=1 (dout <= din); masukan 2..4: en=1 clr=0 (dout <= max(dout, din)).
// Juga memeriksa: reset (dout=0) dan penahanan nilai saat en=0.
// Membaca tb/vectors/maxpool.txt (dibuat tb/gen_unit_vectors.py).
module tb_maxpool2x2;
  logic clk = 0, rst = 1, en = 0, clr = 0;
  logic signed [7:0] din = '0, dout;
  maxpool2x2 dut (.clk(clk), .rst(rst), .en(en), .clr(clr), .din(din), .dout(dout));

  always #5 clk = ~clk;

  integer fd, rc, n, errors;
  integer va, vb, vc, vd, vexp;
  string line;

  task automatic step(input logic e, input logic c, input integer d);
    en = e;
    clr = c;
    din = $signed(d[7:0]);
    @(posedge clk);
    #1;
  endtask

  initial begin
    $dumpfile("tb/maxpool2x2.vcd");
    $dumpvars(0, tb_maxpool2x2);
    n = 0;
    errors = 0;
    repeat (2) @(posedge clk);
    #1;
    if (dout !== 8'sd0) begin
      errors++;
      $display("SALAH: setelah reset dout=%0d, harapan 0", dout);
    end
    rst = 0;
    fd = $fopen("tb/vectors/maxpool.txt", "r");
    if (fd == 0) $fatal(1, "maxpool.txt tidak ditemukan. Jalankan dari root repo.");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d %d %d %d", va, vb, vc, vd, vexp);
        if (rc == 5) begin
          step(1, 1, va);
          step(1, 0, vb);
          step(1, 0, vc);
          step(1, 0, vd);
          n++;
          if (dout !== $signed(vexp[7:0])) begin
            errors++;
            if (errors <= 10) $display("SALAH #%0d: (%0d,%0d,%0d,%0d) dout=%0d harapan=%0d", n, va, vb, vc, vd, dout, vexp);
          end
          step(0, 0, 127);  // en=0: nilai harus tertahan walau din berubah
          if (dout !== $signed(vexp[7:0])) begin
            errors++;
            if (errors <= 10) $display("SALAH #%0d: nilai tidak tertahan saat en=0 (dout=%0d harapan=%0d)", n, dout, vexp);
          end
        end
      end
    end
    $fclose(fd);
    $display("tb_maxpool2x2: %0d jendela, %0d salah", n, errors);
    if (errors == 0 && n > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  end
endmodule
