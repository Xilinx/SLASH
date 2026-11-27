# Definitional proc to organize widgets for parameters.
proc init_gui { IPINST } {
  ipgui::add_param $IPINST -name "Component_Name"
  #Adding Page
  set Page_0 [ipgui::add_page $IPINST -name "Page 0"]
  ipgui::add_param $IPINST -name "ADDR_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ARUSER_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "AWUSER_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "BUSER_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "DATA_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "ID_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "RUSER_WIDTH" -parent ${Page_0}
  ipgui::add_param $IPINST -name "STAGES" -parent ${Page_0}
  ipgui::add_param $IPINST -name "WUSER_WIDTH" -parent ${Page_0}


}

proc update_PARAM_VALUE.ADDR_WIDTH { PARAM_VALUE.ADDR_WIDTH } {
	# Procedure called to update ADDR_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ADDR_WIDTH { PARAM_VALUE.ADDR_WIDTH } {
	# Procedure called to validate ADDR_WIDTH
	return true
}

proc update_PARAM_VALUE.ARUSER_WIDTH { PARAM_VALUE.ARUSER_WIDTH } {
	# Procedure called to update ARUSER_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ARUSER_WIDTH { PARAM_VALUE.ARUSER_WIDTH } {
	# Procedure called to validate ARUSER_WIDTH
	return true
}

proc update_PARAM_VALUE.AWUSER_WIDTH { PARAM_VALUE.AWUSER_WIDTH } {
	# Procedure called to update AWUSER_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.AWUSER_WIDTH { PARAM_VALUE.AWUSER_WIDTH } {
	# Procedure called to validate AWUSER_WIDTH
	return true
}

proc update_PARAM_VALUE.BUSER_WIDTH { PARAM_VALUE.BUSER_WIDTH } {
	# Procedure called to update BUSER_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.BUSER_WIDTH { PARAM_VALUE.BUSER_WIDTH } {
	# Procedure called to validate BUSER_WIDTH
	return true
}

proc update_PARAM_VALUE.DATA_WIDTH { PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to update DATA_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.DATA_WIDTH { PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to validate DATA_WIDTH
	return true
}

proc update_PARAM_VALUE.ID_WIDTH { PARAM_VALUE.ID_WIDTH } {
	# Procedure called to update ID_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.ID_WIDTH { PARAM_VALUE.ID_WIDTH } {
	# Procedure called to validate ID_WIDTH
	return true
}

proc update_PARAM_VALUE.RUSER_WIDTH { PARAM_VALUE.RUSER_WIDTH } {
	# Procedure called to update RUSER_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.RUSER_WIDTH { PARAM_VALUE.RUSER_WIDTH } {
	# Procedure called to validate RUSER_WIDTH
	return true
}

proc update_PARAM_VALUE.STAGES { PARAM_VALUE.STAGES } {
	# Procedure called to update STAGES when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.STAGES { PARAM_VALUE.STAGES } {
	# Procedure called to validate STAGES
	return true
}

proc update_PARAM_VALUE.WUSER_WIDTH { PARAM_VALUE.WUSER_WIDTH } {
	# Procedure called to update WUSER_WIDTH when any of the dependent parameters in the arguments change
}

proc validate_PARAM_VALUE.WUSER_WIDTH { PARAM_VALUE.WUSER_WIDTH } {
	# Procedure called to validate WUSER_WIDTH
	return true
}


proc update_MODELPARAM_VALUE.ID_WIDTH { MODELPARAM_VALUE.ID_WIDTH PARAM_VALUE.ID_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ID_WIDTH}] ${MODELPARAM_VALUE.ID_WIDTH}
}

proc update_MODELPARAM_VALUE.ADDR_WIDTH { MODELPARAM_VALUE.ADDR_WIDTH PARAM_VALUE.ADDR_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ADDR_WIDTH}] ${MODELPARAM_VALUE.ADDR_WIDTH}
}

proc update_MODELPARAM_VALUE.DATA_WIDTH { MODELPARAM_VALUE.DATA_WIDTH PARAM_VALUE.DATA_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.DATA_WIDTH}] ${MODELPARAM_VALUE.DATA_WIDTH}
}

proc update_MODELPARAM_VALUE.AWUSER_WIDTH { MODELPARAM_VALUE.AWUSER_WIDTH PARAM_VALUE.AWUSER_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.AWUSER_WIDTH}] ${MODELPARAM_VALUE.AWUSER_WIDTH}
}

proc update_MODELPARAM_VALUE.ARUSER_WIDTH { MODELPARAM_VALUE.ARUSER_WIDTH PARAM_VALUE.ARUSER_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.ARUSER_WIDTH}] ${MODELPARAM_VALUE.ARUSER_WIDTH}
}

proc update_MODELPARAM_VALUE.WUSER_WIDTH { MODELPARAM_VALUE.WUSER_WIDTH PARAM_VALUE.WUSER_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.WUSER_WIDTH}] ${MODELPARAM_VALUE.WUSER_WIDTH}
}

proc update_MODELPARAM_VALUE.RUSER_WIDTH { MODELPARAM_VALUE.RUSER_WIDTH PARAM_VALUE.RUSER_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.RUSER_WIDTH}] ${MODELPARAM_VALUE.RUSER_WIDTH}
}

proc update_MODELPARAM_VALUE.BUSER_WIDTH { MODELPARAM_VALUE.BUSER_WIDTH PARAM_VALUE.BUSER_WIDTH } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.BUSER_WIDTH}] ${MODELPARAM_VALUE.BUSER_WIDTH}
}

proc update_MODELPARAM_VALUE.STAGES { MODELPARAM_VALUE.STAGES PARAM_VALUE.STAGES } {
	# Procedure called to set VHDL generic/Verilog parameter value(s) based on TCL parameter value
	set_property value [get_property value ${PARAM_VALUE.STAGES}] ${MODELPARAM_VALUE.STAGES}
}

