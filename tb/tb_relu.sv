// Testbench self-checking untuk relu (ReLU + requant): q = min(127, max(0, acc) >> SHIFT).
// Port mengikuti docs/tubes-context.md bagian 10: acc (24 bit bertanda) masuk, q (8 bit bertanda) keluar, kombinasional.
// Membaca tb/vectors/relu.txt (dibuat tb/gen_unit_vectors.py).
module tb_relu;
  logic signed [23:0] acc;
  logic signed [7:0] q;
  relu dut (.acc(acc), .q(q));

  integer fd, rc, n, errors;
  integer vin, vexp;
  string line;

  initial begin
    $dumpfile("tb/relu.vcd");
    $dumpvars(0, tb_relu);
    n = 0;
    errors = 0;
    fd = $fopen("tb/vectors/relu.txt", "r");
    if (fd == 0) $fatal(1, "relu.txt tidak ditemukan. Jalankan dari root repo.");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d", vin, vexp);
        if (rc == 2) begin
          acc = $signed(vin[23:0]);
          #1;
          n++;
          if (q !== $signed(vexp[7:0])) begin
            errors++;
            if (errors <= 10) $display("SALAH #%0d: acc=%0d q=%0d harapan=%0d", n, vin, q, vexp);
          end
        end
      end
    end
    $fclose(fd);
    $display("tb_relu: %0d vektor, %0d salah", n, errors);
    if (errors == 0 && n > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  end
endmodule
