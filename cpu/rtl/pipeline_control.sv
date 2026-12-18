// 控制CPU Pipeline的訊號
module pipeline_control (
    input wire reset,
    input wire stall_id,
    input wire stall_mem,
    input wire redirect,
    input wire exec_stop,
    input wire halted,

    output wire hold_pc,

    output wire flush_id,
    output wire flush_ex,
    output wire flush_mem,

    output wire advance_front,
    output wire advance_mem
);

  wire run_pipeline = !reset && !halted && !stall_mem;

  wire flush_front = run_pipeline && (redirect || exec_stop);

  assign flush_id = reset || flush_front;

  assign flush_ex = reset || flush_front || (run_pipeline && stall_id);

  assign flush_mem = reset;

  assign advance_front = run_pipeline && !flush_front && !stall_id;

  assign advance_mem = run_pipeline;

  assign hold_pc = !run_pipeline || exec_stop || (stall_id && !redirect);

endmodule
