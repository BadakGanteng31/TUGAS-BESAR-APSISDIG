// Testbench self-checking untuk conv3x3 (generator alamat + bobot, kombinasional, F=1).
//   pix_addr = (oy+ky)*8 + (ox+kx), k = ky*3+kx ; w = WC[0][k]
// Membaca tb/vectors/conv3x3.txt: semua 6x6 posisi x 9 tap.
module tb_conv3x3;
  logic [2:0] oy, ox;
  logic [3:0] k;
  logic [5:0] pix_addr;
  logic signed [7:0] w;
  conv3x3 dut (.oy(oy), .ox(ox), .k(k), .pix_addr(pix_addr), .w(w));

  integer fd, rc, n, errors;
  integer voy, vox, vk, vaddr, vw;
  string line;

  initial begin
    $dumpfile("tb/conv3x3.vcd");
    $dumpvars(0, tb_conv3x3);
    n = 0;
    errors = 0;
    fd = $fopen("tb/vectors/conv3x3.txt", "r");
    if (fd == 0) $fatal(1, "conv3x3.txt tidak ditemukan. Jalankan dari root repo.");
    while (!$feof(fd)) begin
      rc = $fgets(line, fd);
      if (rc != 0 && line.len() > 0 && line[0] != "#") begin
        rc = $sscanf(line, "%d %d %d %d %d", voy, vox, vk, vaddr, vw);
        if (rc == 5) begin
          oy = voy[2:0];
          ox = vox[2:0];
          k = vk[3:0];
          #1;
          n++;
          if (pix_addr !== vaddr[5:0] || w !== $signed(vw[7:0])) begin
            errors++;
            if (errors <= 10)
              $display("SALAH #%0d: oy=%0d ox=%0d k=%0d addr=%0d (harapan %0d) w=%0d (harapan %0d)",
                       n, voy, vox, vk, pix_addr, vaddr, w, vw);
          end
        end
      end
    end
    $fclose(fd);
    $display("tb_conv3x3: %0d vektor, %0d salah", n, errors);
    if (errors == 0 && n > 0) $display("PASS");
    else $fatal(1, "FAIL");
    $finish;
  end
endmodule
