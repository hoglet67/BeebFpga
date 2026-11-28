open_project ./bbc_master_spec_next_issue5.xpr

# Reset and re-run synthesis
reset_run synth_1
launch_runs synth_1 -jobs 2
wait_on_run synth_1

# Reset and re-run implementation through bitstream generation
reset_run impl_1
launch_runs impl_1 -to_step write_bitstream -jobs 2
wait_on_run impl_1

close_project
