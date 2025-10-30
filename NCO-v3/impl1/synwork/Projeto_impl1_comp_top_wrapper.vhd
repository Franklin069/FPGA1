--
-- Synopsys
-- Vhdl wrapper for top level design, written on Wed Oct 22 20:40:26 2025
--
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wrapper_for_pwm_nco_demo is
   port (
      clk_i : in std_logic;
      rst_i : in std_logic;
      btn_freq_i : in std_logic;
      btn_extreme_i : in std_logic;
      led_pwm_o : out std_logic_vector(8 downto 0)
   );
end wrapper_for_pwm_nco_demo;

architecture rtl of wrapper_for_pwm_nco_demo is

component pwm_nco_demo
 port (
   clk_i : in std_logic;
   rst_i : in std_logic;
   btn_freq_i : in std_logic;
   btn_extreme_i : in std_logic;
   led_pwm_o : out std_logic_vector (8 downto 0)
 );
end component;

signal tmp_clk_i : std_logic;
signal tmp_rst_i : std_logic;
signal tmp_btn_freq_i : std_logic;
signal tmp_btn_extreme_i : std_logic;
signal tmp_led_pwm_o : std_logic_vector (8 downto 0);

begin

tmp_clk_i <= clk_i;

tmp_rst_i <= rst_i;

tmp_btn_freq_i <= btn_freq_i;

tmp_btn_extreme_i <= btn_extreme_i;

led_pwm_o <= tmp_led_pwm_o;



u1:   pwm_nco_demo port map (
		clk_i => tmp_clk_i,
		rst_i => tmp_rst_i,
		btn_freq_i => tmp_btn_freq_i,
		btn_extreme_i => tmp_btn_extreme_i,
		led_pwm_o => tmp_led_pwm_o
       );
end rtl;
