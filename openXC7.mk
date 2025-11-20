NEXTPNR_XILINX_DIR ?= /snap/openxc7/current/opt/nextpnr-xilinx
NEXTPNR_XILINX_PYTHON_DIR ?= ${NEXTPNR_XILINX_DIR}/python
PRJXRAY_DB_DIR ?= ${NEXTPNR_XILINX_DIR}/external/prjxray-db

DBPART = $(shell echo ${PART} | sed -e 's/-[0-9]//g')
SPEEDGRADE = $(shell echo ${PART} | sed -e 's/.*\-\([0-9]\)/\1/g')

BUILD_DIR ?= build

CHIPDB ?= ./chipdb/
ifeq ($(CHIPDB),)
CHIPDB = ./chipdb/
endif

PYPY3 ?= pypy3

TOP ?= ${PROJECT}
TOP_MODULE ?= ${TOP}
TOP_VERILOG ?= ${SOURCE_DIR}/${TOP}.v

PNR_DEBUG ?= # --verbose --debug

XDC ?= ${SOURCE_DIR}/${PROJECT}.xdc

.PHONY: all
all: ${BUILD_DIR}/${PROJECT}.bit

.PHONY: program
program:
	@if [ -f "${BUILD_DIR}/${PROJECT}.bit" ]; then \
		openFPGALoader -c ${CABLE} --fpga-part ${DBPART} --bitstream ${BUILD_DIR}/${PROJECT}.bit; \
	else \
		echo "Error: ${BUILD_DIR}/${PROJECT}.bit not exist, please run 'make all'"; \
		exit 1; \
	fi

${BUILD_DIR}/${PROJECT}.json: ${TOP_VERILOG} ${ADDITIONAL_SOURCES} mkbuilddir
	yosys -p "synth_xilinx -flatten -abc9 ${SYNTH_OPTS} -arch xc7 -top ${TOP_MODULE}; write_json ${BUILD_DIR}/${PROJECT}.json" $< ${ADDITIONAL_SOURCES}
	@echo -e "Generate JSON..."

# The chip database only needs to be generated once
# that is why we don't clean it with make clean
${CHIPDB}/${DBPART}.bin:
	${PYPY3} ${NEXTPNR_XILINX_PYTHON_DIR}/bbaexport.py --device ${PART} --bba ${DBPART}.bba
	bbasm -l ${DBPART}.bba ${CHIPDB}/${DBPART}.bin
	rm -f ${DBPART}.bba
	@echo -e "Generate chip database..."

${BUILD_DIR}/${PROJECT}.fasm: ${BUILD_DIR}/${PROJECT}.json ${CHIPDB}/${DBPART}.bin ${XDC}
	nextpnr-xilinx --chipdb ${CHIPDB}/${DBPART}.bin --xdc ${XDC} --json ${BUILD_DIR}/${PROJECT}.json --fasm $@ ${PNR_ARGS} ${PNR_DEBUG}
	@echo -e "Place and Route completed..."

${BUILD_DIR}/${PROJECT}.frames: ${BUILD_DIR}/${PROJECT}.fasm
	fasm2frames --part ${PART} --db-root ${PRJXRAY_DB_DIR}/${FAMILY} $< > $@
	@echo -e "Generate frames..."

${BUILD_DIR}/${PROJECT}.bit: ${BUILD_DIR}/${PROJECT}.frames
	xc7frames2bit --part_file ${PRJXRAY_DB_DIR}/${FAMILY}/${PART}/part.yaml --part_name ${PART} --frm_file $< --output_file $@
	@echo -e "Generate bitstream..."

.PHONY: mkbuilddir
mkbuilddir:
	@mkdir -p ${BUILD_DIR}

.PHONY: clean
clean:
	@rm -rf ${BUILD_DIR}