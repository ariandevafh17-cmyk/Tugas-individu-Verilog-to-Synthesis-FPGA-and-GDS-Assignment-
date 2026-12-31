module morse_tx_core #(
    parameter UNIT_TICKS = 4,
    parameter TICK_W     = 4
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire [4:0] char_in,
    output reg        morse_out,
    output reg        busy,
    output reg        done
);

    localparam [2:0] S_IDLE = 3'd0;
    localparam [2:0] S_LOAD = 3'd1;
    localparam [2:0] S_DOT  = 3'd2;
    localparam [2:0] S_DASH = 3'd3;
    localparam [2:0] S_GAP  = 3'd4;
    localparam [2:0] S_DONE = 3'd5;

    // Catatan: pastikan 2^TICK_W > 3 * UNIT_TICKS
    localparam [TICK_W-1:0] ONE      = {{(TICK_W-1){1'b0}}, 1'b1};
    localparam [TICK_W-1:0] DOT_END  = UNIT_TICKS - 1;
    localparam [TICK_W-1:0] DASH_END = (3 * UNIT_TICKS) - 1;

    reg [2:0]        state;
    reg [3:0]        pat;
    reg [2:0]        rem_len;
    reg [TICK_W-1:0] tick_cnt;

    reg [3:0] lut_pat;
    reg [2:0] lut_len;

    // Tabel kode Morse internasional A-Z (MSB-first: 0 = dot, 1 = dash)
    always @(*) begin
        lut_pat = 4'b0000;
        lut_len = 3'd0;
        case (char_in)
            5'd0:  begin lut_pat = 4'b0100; lut_len = 3'd2; end // A: .-
            5'd1:  begin lut_pat = 4'b1000; lut_len = 3'd4; end // B: -...
            5'd2:  begin lut_pat = 4'b1010; lut_len = 3'd4; end // C: -.-.
            5'd3:  begin lut_pat = 4'b1000; lut_len = 3'd3; end // D: -..
            5'd4:  begin lut_pat = 4'b0000; lut_len = 3'd1; end // E: .
            5'd5:  begin lut_pat = 4'b0010; lut_len = 3'd4; end // F: ..-.
            5'd6:  begin lut_pat = 4'b1100; lut_len = 3'd3; end // G: --.
            5'd7:  begin lut_pat = 4'b0000; lut_len = 3'd4; end // H: ....
            5'd8:  begin lut_pat = 4'b0000; lut_len = 3'd2; end // I: ..
            5'd9:  begin lut_pat = 4'b0111; lut_len = 3'd4; end // J: .---
            5'd10: begin lut_pat = 4'b1010; lut_len = 3'd3; end // K: -.-
            5'd11: begin lut_pat = 4'b0100; lut_len = 3'd4; end // L: .-..
            5'd12: begin lut_pat = 4'b1100; lut_len = 3'd2; end // M: --
            5'd13: begin lut_pat = 4'b1000; lut_len = 3'd2; end // N: -.
            5'd14: begin lut_pat = 4'b1110; lut_len = 3'd3; end // O: ---
            5'd15: begin lut_pat = 4'b0110; lut_len = 3'd4; end // P: .--.
            5'd16: begin lut_pat = 4'b1101; lut_len = 3'd4; end // Q: --.-
            5'd17: begin lut_pat = 4'b0100; lut_len = 3'd3; end // R: .-.
            5'd18: begin lut_pat = 4'b0000; lut_len = 3'd3; end // S: ...
            5'd19: begin lut_pat = 4'b1000; lut_len = 3'd1; end // T: -
            5'd20: begin lut_pat = 4'b0010; lut_len = 3'd3; end // U: ..-
            5'd21: begin lut_pat = 4'b0001; lut_len = 3'd4; end // V: ...-
            5'd22: begin lut_pat = 4'b0110; lut_len = 3'd3; end // W: .--
            5'd23: begin lut_pat = 4'b1001; lut_len = 3'd4; end // X: -..-
            5'd24: begin lut_pat = 4'b1011; lut_len = 3'd4; end // Y: -.--
            5'd25: begin lut_pat = 4'b1100; lut_len = 3'd4; end // Z: --..
            default: begin lut_pat = 4'b0000; lut_len = 3'd0; end
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            pat       <= 4'b0000;
            rem_len   <= 3'd0;
            tick_cnt  <= {TICK_W{1'b0}};
            morse_out <= 1'b0;
            busy      <= 1'b0;
            done      <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    morse_out <= 1'b0;
                    busy      <= 1'b0;
                    done      <= 1'b0;
                    tick_cnt  <= {TICK_W{1'b0}};
                    if (start) begin
                        busy  <= 1'b1;
                        state <= S_LOAD;
                    end
                end

                S_LOAD: begin
                    morse_out <= 1'b0;
                    busy      <= 1'b1;
                    done      <= 1'b0;
                    tick_cnt  <= {TICK_W{1'b0}};
                    if (lut_len == 3'd0) begin
                        busy  <= 1'b0;
                        done  <= 1'b1;
                        state <= S_DONE;
                    end else begin
                        pat       <= lut_pat;
                        rem_len   <= lut_len;
                        morse_out <= 1'b1;
                        state     <= lut_pat[3] ? S_DASH : S_DOT;
                    end
                end

                S_DOT: begin
                    morse_out <= 1'b1;
                    busy      <= 1'b1;
                    done      <= 1'b0;
                    if (tick_cnt == DOT_END) begin
                        tick_cnt <= {TICK_W{1'b0}};
                        if (rem_len > 3'd1) begin
                            pat       <= {pat[2:0], 1'b0};
                            rem_len   <= rem_len - 3'd1;
                            morse_out <= 1'b0;
                            state     <= S_GAP;
                        end else begin
                            morse_out <= 1'b0;
                            busy      <= 1'b0;
                            done      <= 1'b1;
                            state     <= S_DONE;
                        end
                    end else begin
                        tick_cnt <= tick_cnt + ONE;
                    end
                end

                S_DASH: begin
                    morse_out <= 1'b1;
                    busy      <= 1'b1;
                    done      <= 1'b0;
                    if (tick_cnt == DASH_END) begin
                        tick_cnt <= {TICK_W{1'b0}};
                        if (rem_len > 3'd1) begin
                            pat       <= {pat[2:0], 1'b0};
                            rem_len   <= rem_len - 3'd1;
                            morse_out <= 1'b0;
                            state     <= S_GAP;
                        end else begin
                            morse_out <= 1'b0;
                            busy      <= 1'b0;
                            done      <= 1'b1;
                            state     <= S_DONE;
                        end
                    end else begin
                        tick_cnt <= tick_cnt + ONE;
                    end
                end

                S_GAP: begin
                    morse_out <= 1'b0;
                    busy      <= 1'b1;
                    done      <= 1'b0;
                    if (tick_cnt == DOT_END) begin
                        tick_cnt  <= {TICK_W{1'b0}};
                        morse_out <= 1'b1;
                        state     <= pat[3] ? S_DASH : S_DOT;
                    end else begin
                        tick_cnt <= tick_cnt + ONE;
                    end
                end

                S_DONE: begin
                    morse_out <= 1'b0;
                    busy      <= 1'b0;
                    done      <= 1'b0;
                    tick_cnt  <= {TICK_W{1'b0}};
                    state     <= S_IDLE;
                end

                default: begin
                    state     <= S_IDLE;
                    morse_out <= 1'b0;
                    busy      <= 1'b0;
                    done      <= 1'b0;
                    tick_cnt  <= {TICK_W{1'b0}};
                end
            endcase
        end
    end

endmodule
