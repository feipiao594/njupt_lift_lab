echo -e "\e[36m[INFO]\e[0m Create FPGA bitstream..."
make all > /dev/null 2>&1
echo -e "Bitstream will be created at build directory."

echo -e "\e[36m[INFO]\e[0m Transfer bitstream to FPGA..."
sudo env "PATH=$PATH" make program