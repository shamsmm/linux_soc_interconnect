module dbus_interconnect(
    master_bus_if.ic dbus_if_core0,
    master_bus_if.ic dbus_if_dm0,
    slave_bus_if.ic dbus_if_mem0,
    slave_bus_if.ic dbus_if_gpio0,
    slave_bus_if.ic dbus_if_clit0,
    input clk,
    input rst_n
);

// Two masters, one bus. A master holds breq until it is done and starts only when it has bgnt.
// The core wins if both ask in the same cycle, it always lets go between two accesses.
logic dm_owns, dm_owned;

always_comb dm_owns = dbus_if_dm0.breq && (dm_owned || !dbus_if_core0.breq);

always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        dm_owned <= 0;
    else
        dm_owned <= dm_owns;

// the master that owns the bus
logic [31:0] wdata, addr, rdata;
tsize_e tsize;
ttype_e ttype;
logic bstart, bdone, berror;

always_comb begin
    wdata = dm_owns ? dbus_if_dm0.wdata : dbus_if_core0.wdata;
    addr = dm_owns ? dbus_if_dm0.addr : dbus_if_core0.addr;
    tsize = dm_owns ? dbus_if_dm0.tsize : dbus_if_core0.tsize;
    ttype = dm_owns ? dbus_if_dm0.ttype : dbus_if_core0.ttype;
    bstart = dm_owns ? dbus_if_dm0.bstart : dbus_if_core0.bstart;

    dbus_if_dm0.bgnt = dm_owns;
    dbus_if_dm0.rdata = rdata;
    dbus_if_dm0.bdone = dm_owns && bdone;
    dbus_if_dm0.berror = dm_owns && berror;

    dbus_if_core0.bgnt = dbus_if_core0.breq && !dm_owns;
    dbus_if_core0.rdata = rdata;
    dbus_if_core0.bdone = !dm_owns && bdone;
    dbus_if_core0.berror = !dm_owns && berror;
end

always_comb begin
    // connect to bus
    dbus_if_mem0.wdata = wdata;
    dbus_if_mem0.addr = addr;
    dbus_if_mem0.tsize = tsize;
    dbus_if_mem0.bstart = bstart;
    dbus_if_mem0.ttype = ttype;

    // connect to bus
    dbus_if_gpio0.wdata = wdata;
    dbus_if_gpio0.addr = addr;
    dbus_if_gpio0.tsize = tsize;
    dbus_if_gpio0.bstart = bstart;
    dbus_if_gpio0.ttype = ttype;

    // connect to bus
    dbus_if_clit0.wdata = wdata;
    dbus_if_clit0.addr = addr;
    dbus_if_clit0.tsize = tsize;
    dbus_if_clit0.bstart = bstart;
    dbus_if_clit0.ttype = ttype;

    // prevent latch
    dbus_if_mem0.ss = 1'b0;
    dbus_if_gpio0.ss = 1'b0;
    dbus_if_clit0.ss = 1'b0;

    // poor man's multiplexor
    case(addr[31:28])
        4'h3: begin
            bdone = dbus_if_gpio0.bdone;
            berror = dbus_if_gpio0.berror;
            rdata = dbus_if_gpio0.rdata;
            dbus_if_gpio0.ss = 1'b1;
        end
        4'hF: begin
            bdone = dbus_if_mem0.bdone;
            berror = dbus_if_mem0.berror;
            rdata = dbus_if_mem0.rdata;
            dbus_if_mem0.ss = 1'b1;
        end
        4'hE: begin
            bdone = dbus_if_clit0.bdone;
            berror = dbus_if_clit0.berror;
            rdata = dbus_if_clit0.rdata;
            dbus_if_clit0.ss = 1'b1;
        end
        // nobody lives here, answer with an error or the master waits forever
        default: begin
            bdone = 1'b0;
            berror = 1'b1;
            rdata = 32'b0;
        end
    endcase
end

endmodule
