// Checks the fir_txn constraint: randomizes 2000 samples and reports how often
// each corner value appears. Passes if every corner is between 5% and 20% and
// at least half of the samples are ordinary values.
module test_txn;
  import fir_tb_pkg::*;

  initial begin
    static fir_txn t = new();
    static int n = 2000;
    int n_min = 0, n_max = 0, n_zero = 0, n_other = 0;
    bit ok;

    repeat (n) begin
      if (t.randomize() == 0) $fatal(1, "randomize failed");
      if      (t.sample == 16'sh8000) n_min++;
      else if (t.sample == 16'sh7FFF) n_max++;
      else if (t.sample == 16'sh0000) n_zero++;
      else                            n_other++;
    end

    $display("min %0d (%0d%%)  max %0d (%0d%%)  zero %0d (%0d%%)  other %0d (%0d%%)",
             n_min, n_min*100/n, n_max, n_max*100/n, n_zero, n_zero*100/n, n_other, n_other*100/n);
    ok = (n_min  >= n/20 && n_min  <= n/5) &&
         (n_max  >= n/20 && n_max  <= n/5) &&
         (n_zero >= n/20 && n_zero <= n/5) &&
         (n_other >= n/2);
    $display("%s", ok ? "TXN PASS" : "TXN FAIL");
    $finish;
  end
endmodule
