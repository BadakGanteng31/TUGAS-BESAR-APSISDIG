// Testbench self-checking untuk mac_int8 (MAC serial, akumulator 24 bit bertanda).
//   rst: acc=0 | en&clr: acc=init+a*b | en&!clr: acc=acc+a*b | en=0: tahan.
// Membaca tb/vectors/mac.txt: satu baris = satu siklus; acc dibandingkan sesudah tepi clock.
module tb_mac_int8;
  logic clk = 0, rst = 0, en = 0, clr = 0;
  logic signed [23:0] init = '0, acc;
  logic signed [7:0] a = '0, b = '0;
  mac_int8 dut (.clk(clk), .rst(rst), .en(en), .clr(clr), .init(init), .a(a), .b(b), .acc(acc));

  always #5 clk = ~clk;

  integer fd, rc, n, errors;
  integer vrst, ven, vclr, vinit, va, vb, vexp;
  string line;

  initial begin
    $dumpfile("tb/mac_int8.vcd");
    $dumpvars(0, tb_mac_int8);
    n = 0;
    errors = 0;
    fd = $fopen("tb/vectors/mac.txt", "r");
    if (fd == 0) $fatal(1, "mac.txt tidak ditemukan. Jalankan dari root repo.");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d %d %d %d %d %d", vrst, ven, vclr, vinit, va, vb, vexp);
        if (rc == 7) begin
          rst = vrst[0];
          en = ven[0];
          clr = vclr[0];
          init = $signed(vinit[23:0]);
          a = $signed(va[7:0]);
          b = $signed(vb[7:0]);
          @(posedge clk);
          #1;
          n++;
          if (acc !== $signed(vexp[23:0])) begin
            errors++;
            if (errors <= 10)
              $display("SALAH #%0d: rst=%0d en=%0d clr=%0d init=%0d a=%0d b=%0d acc=%0d harapan=%0d",
                       n, vrst, ven, vclr, vinit, va, vb, acc, vexp);
          end
        end
      end
    end
    $fclose(fd);
    $display("tb_mac_int8: %0d siklus, %0d salah", n, errors);
    if (errors == 0 && n > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  end
endmodule
