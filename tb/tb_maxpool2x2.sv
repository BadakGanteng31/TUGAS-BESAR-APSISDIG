// Testbench self-checking untuk maxpool2x2. Membaca tb/vectors/maxpool.txt.
// USULAN PORT (sesuaikan dengan Labiib bila berbeda): kombinasional, a b c d -> y, ACC_W bit bertanda.
module tb_maxpool2x2;
  localparam int ACC_W = 24;

  logic signed [ACC_W-1:0] a, b, c, d, y;
  maxpool2x2 #(.ACC_W(ACC_W)) dut (.a(a), .b(b), .c(c), .d(d), .y(y));

  integer fd, rc, n, errors;
  integer va, vb, vc, vd, vexp;
  string line;

  initial begin
    $dumpfile("tb/maxpool2x2.vcd");
    $dumpvars(0, tb_maxpool2x2);
    n = 0;
    errors = 0;
    fd = $fopen("tb/vectors/maxpool.txt", "r");
    if (fd == 0) $fatal(1, "maxpool.txt tidak ditemukan. Jalankan dari root repo setelah python tb/gen_unit_vectors.py");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d %d %d %d", va, vb, vc, vd, vexp);
        if (rc == 5) begin
          a = $signed(va[ACC_W-1:0]);
          b = $signed(vb[ACC_W-1:0]);
          c = $signed(vc[ACC_W-1:0]);
          d = $signed(vd[ACC_W-1:0]);
          #1;
          n++;
          if (y !== $signed(vexp[ACC_W-1:0])) begin
            errors++;
            if (errors <= 10) $display("SALAH #%0d: (%0d,%0d,%0d,%0d) y=%0d harapan=%0d", n, va, vb, vc, vd, y, vexp);
          end
        end
      end
    end
    $fclose(fd);
    $display("tb_maxpool2x2: %0d vektor, %0d salah", n, errors);
    if (errors == 0 && n > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  end
endmodule
