// Testbench self-checking untuk relu. Membaca tb/vectors/relu.txt (dibuat tb/gen_unit_vectors.py).
// USULAN PORT (sesuaikan dengan Labiib bila berbeda): kombinasional, din -> dout, ACC_W bit bertanda.
module tb_relu;
  localparam int ACC_W = 24;

  logic signed [ACC_W-1:0] din, dout;
  relu #(.ACC_W(ACC_W)) dut (.din(din), .dout(dout));

  integer fd, rc, n, errors;
  integer vin, vexp;
  string line;

  initial begin
    $dumpfile("tb/relu.vcd");
    $dumpvars(0, tb_relu);
    n = 0;
    errors = 0;
    fd = $fopen("tb/vectors/relu.txt", "r");
    if (fd == 0) $fatal(1, "relu.txt tidak ditemukan. Jalankan dari root repo setelah python tb/gen_unit_vectors.py");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d", vin, vexp);
        if (rc == 2) begin
          din = $signed(vin[ACC_W-1:0]);
          #1;
          n++;
          if (dout !== $signed(vexp[ACC_W-1:0])) begin
            errors++;
            if (errors <= 10) $display("SALAH #%0d: din=%0d dout=%0d harapan=%0d", n, vin, dout, vexp);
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
