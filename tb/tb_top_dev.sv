// tb_top_dev - testbench PENGEMBANG milik Raenaldi untuk menguji modul kontrol.
// Testbench resmi tim tetap tanggung jawab Deftrian (verification engineer).
//
// Self-checking terhadap tb/vectors/golden.txt (dibangkitkan tb/export_vectors.py, milik Deftrian):
//   - 10 skor FC dan digit dibandingkan bit-exact per vektor (200 gambar test + 3 kasus tepi)
//   - latensi inferensi diukur dan dicek
//   - cakupan: setiap state dan setiap transisi FSM harus terlewati
//   - skenario khusus: pix_valid berjeda, start saat sibuk (diabaikan), reset di tengah inferensi
// Cetak PASS atau FAIL di akhir. Waveform: tb/tb_top_dev.vcd (3 gambar pertama).
`timescale 1ns/1ps
module tb_top_dev;
    localparam int MAX_IMG     = 203;
    localparam int LAT_EXPECT  = 416;  // siklus komputasi per gambar (lihat ctrl_fsm.sv)
    localparam int N_STATE     = 6;
    localparam int N_TRANS     = 10;

    logic       clk = 0, rst = 1, pix_valid = 0, start = 0;
    logic [7:0] pix_in = '0;
    logic [3:0] digit;
    logic       done;

    parameter int ACC_W = 24;  // run_dev.sh juga menguji 18
    top #(.ACC_W(ACC_W)) dut (.clk, .rst, .pix_in, .pix_valid, .start, .digit, .done);

    always #5 clk = ~clk;

    // ---------------- data golden ----------------
    logic [7:0]  g_pix   [64];
    int          g_id, g_label, g_pred;
    int          g_score [10];

    int errors = 0, n_img = 0, n_berlabel = 0, n_benar_label = 0;
    int score_seen;

    // ---------------- cakupan FSM ----------------
    bit visited [N_STATE];
    bit trans   [N_STATE][N_STATE];
    int prev_state = -1;
    int lat_cnt;
    string nama [N_STATE] = '{"IDLE", "LOAD", "CONV", "FC", "DRAIN", "DONE"};
    // transisi yang harus terlewati (indeks state = urutan enum di ctrl_fsm)
    int harus [N_TRANS][2] = '{'{0,0}, '{0,1}, '{1,1}, '{1,2}, '{2,2}, '{2,3}, '{3,3}, '{3,4},
                               '{4,5}, '{5,0}};

    always @(posedge clk) begin
        int s;
        s = int'(dut.u_ctrl.state);
        if (!rst) begin
            visited[s] = 1;
            if (prev_state >= 0) trans[prev_state][s] = 1;
            prev_state = s;
        end else begin
            prev_state = -1;
        end
    end

    // cek skor FC saat argmax menerima skor
    always @(posedge clk) begin
        if (!rst && dut.am_en && score_seen >= 0) begin
            if (dut.acc !== ACC_W'(g_score[dut.j_prev])) begin
                $display("FAIL img %0d: skor[%0d] = %0d, harus %0d", n_img, dut.j_prev, dut.acc, g_score[dut.j_prev]);
                errors++;
            end
            score_seen++;
        end
    end

    task automatic kirim_gambar(input bit jeda, input bit start_saat_sibuk);
        // start
        @(negedge clk) start = 1;
        @(negedge clk) start = 0;
        for (int p = 0; p < 64; p++) begin
            if (jeda && (p % 7 == 3)) begin  // sisipkan siklus pix_valid=0
                pix_valid = 0;
                @(negedge clk);
            end
            pix_valid = 1;
            pix_in    = g_pix[p];
            @(negedge clk);
        end
        pix_valid = 0;
        pix_in    = '0;
        // ukur latensi sampai done
        lat_cnt = 0;
        while (!done) begin
            if (start_saat_sibuk && lat_cnt == 50) start = 1;
            else start = 0;
            lat_cnt++;
            @(negedge clk);
        end
        lat_cnt++;  // siklus DONE ikut dihitung
        start = 0;
    endtask

    task automatic cek_hasil();
        @(negedge clk);  // digit diregister saat done
        if (digit !== g_pred[3:0]) begin
            $display("FAIL img %0d: digit = %0d, harus %0d", n_img, digit, g_pred);
            errors++;
        end
        if (score_seen != 10) begin
            $display("FAIL img %0d: argmax menerima %0d skor, harus 10", n_img, score_seen);
            errors++;
        end
        if (lat_cnt != LAT_EXPECT) begin
            $display("FAIL img %0d: latensi %0d siklus, harus %0d", n_img, lat_cnt, LAT_EXPECT);
            errors++;
        end
        if (g_label >= 0) begin  // label -1 = kasus tepi tanpa label asli
            n_berlabel++;
            if (digit == g_label[3:0]) n_benar_label++;
        end
    endtask

    int fd, r;
    string baris;
    initial begin
        $dumpfile("tb/tb_top_dev.vcd");
        $dumpvars(0, tb_top_dev);
        score_seen = -1;

        fd = $fopen("tb/vectors/golden.txt", "r");
        if (fd == 0) begin
            $display("FAIL: tb/vectors/golden.txt tidak bisa dibuka");
            $finish;
        end

        r = $fgets(baris, fd);  // lewati baris komentar '# id label ...'

        repeat (3) @(negedge clk);
        rst = 0;
        repeat (3) @(negedge clk);  // IDLE -> IDLE

        while (n_img < MAX_IMG) begin
            r = $fscanf(fd, "%d %d %d", g_id, g_label, g_pred);
            if (r != 3) break;
            for (int p = 0; p < 64; p++) r = $fscanf(fd, "%d", g_pix[p]);
            for (int i = 0; i < 10; i++) r = $fscanf(fd, "%d", g_score[i]);
            if (r != 1) break;

            // gambar 1: reset di tengah konvolusi, lalu ulangi gambar yang sama
            if (n_img == 1) begin
                @(negedge clk) start = 1;
                @(negedge clk) start = 0;
                for (int p = 0; p < 64; p++) begin
                    pix_valid = 1;
                    pix_in    = g_pix[p];
                    @(negedge clk);
                end
                pix_valid = 0;
                repeat (100) @(negedge clk);
                rst = 1;
                @(negedge clk) rst = 0;
                if (int'(dut.u_ctrl.state) != 0 || done !== 1'b0) begin
                    $display("FAIL: setelah reset state=%0d done=%b, harus IDLE dan 0",
                             int'(dut.u_ctrl.state), done);
                    errors++;
                end
            end

            score_seen = 0;
            kirim_gambar(n_img % 2 == 0, n_img == 2);
            cek_hasil();
            score_seen = -1;
            n_img++;
            if (n_img == 3) $dumpoff;
            repeat (2) @(negedge clk);
        end
        $fclose(fd);

        // ---------------- laporan cakupan ----------------
        begin
            for (int s = 0; s < N_STATE; s++)
                if (!visited[s]) begin
                    $display("FAIL cakupan: state %s tidak pernah dikunjungi", nama[s]);
                    errors++;
                end
            for (int t = 0; t < N_TRANS; t++) begin
                if (!trans[harus[t][0]][harus[t][1]]) begin
                    $display("FAIL cakupan: transisi %s -> %s tidak terlewati",
                             nama[harus[t][0]], nama[harus[t][1]]);
                    errors++;
                end
            end
            for (int a = 0; a < N_STATE; a++)
                for (int b = 0; b < N_STATE; b++)
                    if (trans[a][b]) $display("  transisi %-8s -> %s", nama[a], nama[b]);
        end

        $display("gambar diuji          : %0d", n_img);
        $display("latensi per gambar    : %0d siklus setelah piksel terakhir (+64 siklus muat)", LAT_EXPECT);
        $display("cocok dengan label    : %0d/%0d (kasus tepi tanpa label tidak dihitung)", n_benar_label, n_berlabel);
        if (errors == 0) $display("PASS");
        else             $display("FAIL (%0d kesalahan)", errors);
        $finish;
    end

    initial begin
        #50_000_000;
        $display("FAIL: timeout");
        $finish;
    end
endmodule
