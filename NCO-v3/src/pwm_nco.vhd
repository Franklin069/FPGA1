library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pwm_nco_demo is
    port(
        clk_i         : in  std_logic; 
        rst_i         : in  std_logic; 
        btn_freq_i    : in  std_logic; 
        btn_extreme_i : in  std_logic; 
        led_pwm_o     : out std_logic_vector(8 downto 0)
    );
end entity;

architecture rtl of pwm_nco_demo is

    -- 1. Declaração do componente NCO (sem mudanças)
    component nco is
        generic(
            C_PHASE_WIDTH : integer := 8;
            C_MULT_WIDTH  : integer := 2;
            C_SINE_WITDH  : integer := 16
        );
        port(
            rst     : in  std_logic;
            clk     : in  std_logic;
            enable	: in  std_logic;
            fcw     : in  std_logic_vector(C_PHASE_WIDTH-1 downto 0);
            pcw     : in  std_logic_vector(C_PHASE_WIDTH-1 downto 0);
            acw     : in  std_logic_vector(C_MULT_WIDTH-1 downto 0);
            sine    : out std_logic_vector(C_SINE_WITDH-1 downto 0)
        );
    end component;

    --============= Sinais - Bloco 1: Prescalers e Clocks =============

    -- CORREÇÃO 1: Alterado de 'integer' para 'unsigned'
    -- Tick de ~10 Hz (25.000.000 / 2.500.000 = 10 Hz)
    constant C_NCO_TICK_MAX : unsigned(21 downto 0) := to_unsigned(2500000 - 1, 22);
    signal nco_tick_cnt     : unsigned(21 downto 0);
    signal nco_enable_tick  : std_logic; -- Pulso de 1 ciclo a 10 Hz

    -- Sinal para o "modo extremo" (blink rápido de ~24 Hz)
    signal extreme_blink_signal : std_logic;
    
    -- Prescaler para o debouncer dos botões (tick de ~1ms)
    constant C_DEBOUNCE_MAX : integer := 25000 - 1;
    signal debounce_cnt     : integer range 0 to C_DEBOUNCE_MAX;
    signal debounce_tick    : std_logic; -- Pulso de 1 ciclo a 1 kHz

    --============= Sinais - Bloco 2: Botões e Estado =============
    
    -- Sinais do Debouncer para o botão de frequência
    signal btn_freq_raw     : std_logic_vector(2 downto 0);
    signal btn_freq_level   : std_logic := '1'; -- '0' = pressionado
    signal btn_freq_prev    : std_logic := '1';
    signal btn_freq_pulse   : std_logic := '0'; -- Pulso de 1 ciclo no tick de debounce

    -- Nível do debouncer para o botão de modo extremo
    signal btn_extreme_raw  : std_logic_vector(2 downto 0);
    signal btn_extreme_level : std_logic := '1'; -- '0' = pressionado
    
    -- Estado da frequência para o NCO 9 (0, 1, 2 ou 3)
    signal freq_state : unsigned(1 downto 0) := (others => '0');
    
    --============= Sinais - Bloco 3: Lógica NCO e PWM =============

    -- FCWs (taxas de fade) fixos para os 8 LEDs iniciais
    type t_fcw_array is array (0 to 7) of std_logic_vector(7 downto 0);
    constant C_FCW_FIXED : t_fcw_array := (
        0 => std_logic_vector(to_unsigned(10, 8)), 1 => std_logic_vector(to_unsigned(20, 8)),
        2 => std_logic_vector(to_unsigned(30, 8)), 3 => std_logic_vector(to_unsigned(40, 8)),
        4 => std_logic_vector(to_unsigned(50, 8)), 5 => std_logic_vector(to_unsigned(60, 8)),
        6 => std_logic_vector(to_unsigned(70, 8)), 7 => std_logic_vector(to_unsigned(80, 8))
    );

    -- FCWs (taxas de fade) para o LED 9 (selecionável)
    type t_fcw_select is array (0 to 3) of std_logic_vector(7 downto 0);
    constant C_FCW_SELECT : t_fcw_select := (
        0 => std_logic_vector(to_unsigned(13, 8)), 1 => std_logic_vector(to_unsigned(26, 8)),
        2 => std_logic_vector(to_unsigned(51, 8)), 3 => std_logic_vector(to_unsigned(102, 8))
    );
    signal fcw_9_signal : std_logic_vector(7 downto 0);

    -- 9 sinais de saída dos NCOs (16 bits cada)
    type t_sine_array is array (0 to 8) of std_logic_vector(15 downto 0);
    signal sine_out : t_sine_array;
    
    -- CORREÇÃO 2: Novo tipo e sinal para os 9 FCWs
    type t_fcw_array_9 is array (0 to 8) of std_logic_vector(7 downto 0);
    signal all_nco_fcw : t_fcw_array_9;
    
    -- Contador global de PWM (16 bits, roda a 25MHz)
    signal pwm_counter : unsigned(15 downto 0) := (others => '0');
    
    -- 9 sinais de saída PWM (antes do MUX final)
    signal pwm_out : std_logic_vector(8 downto 0);

begin

    --============= Processo 1: Prescalers e Geradores de Tick =============
    process(clk_i, rst_i)
    begin
        if rst_i = '0' then
            -- CORREÇÃO 1: Usar (others => '0') para resetar o unsigned
            nco_tick_cnt <= (others => '0'); 
            nco_enable_tick <= '0';
            debounce_cnt <= 0;
            debounce_tick <= '0';
            pwm_counter <= (others => '0');
        elsif rising_edge(clk_i) then
            
            -- Contador PWM (roda sempre)
            pwm_counter <= pwm_counter + 1;
            
            -- Tick do NCO (10 Hz)
            if nco_tick_cnt = C_NCO_TICK_MAX then
                -- CORREÇÃO 1: Usar (others => '0') para resetar o unsigned
                nco_tick_cnt <= (others => '0'); 
                nco_enable_tick <= '1';
            else
                nco_tick_cnt <= nco_tick_cnt + 1;
                nco_enable_tick <= '0';
            end if;

            -- Tick do Debouncer (1 kHz)
            if debounce_cnt = C_DEBOUNCE_MAX then
                debounce_cnt <= 0;
                debounce_tick <= '1';
            else
                debounce_cnt <= debounce_cnt + 1;
                debounce_tick <= '0';
            end if;
            
        end if;
    end process;

    -- CORREÇÃO 1: Esta linha agora é válida
    extreme_blink_signal <= nco_tick_cnt(20);

    --============= Processo 2: Debouncer e Máquina de Estados =============
    -- (Este processo já estava correto e implementa o reset para os botões)
    process(clk_i, rst_i)
    begin
        if rst_i = '0' then
            -- Reseta os botões e o estado
            btn_freq_raw <= (others => '1');
            btn_freq_level <= '1';
            btn_freq_prev <= '1';
            btn_freq_pulse <= '0';
            btn_extreme_raw <= (others => '1');
            btn_extreme_level <= '1';
            freq_state <= (others => '0');
            
        elsif rising_edge(clk_i) then
            
            btn_freq_pulse <= '0'; 
            
            if debounce_tick = '1' then
                -- Debouncer Botão Frequência
                btn_freq_raw <= btn_freq_raw(1 downto 0) & btn_freq_i;
                if btn_freq_raw = "000" then
                    btn_freq_level <= '0'; -- Pressionado
                elsif btn_freq_raw = "111" then
                    btn_freq_level <= '1'; -- Solto
                end if;

                -- Debouncer Botão Extremo
                btn_extreme_raw <= btn_extreme_raw(1 downto 0) & btn_extreme_i;
                if btn_extreme_raw = "000" then
                    btn_extreme_level <= '0'; -- Pressionado
                elsif btn_extreme_raw = "111" then
                    btn_extreme_level <= '1'; -- Solto
                end if;
                
                -- Detecção de Borda de Descida (Pressionar o botão)
                if btn_freq_level = '0' and btn_freq_prev = '1' then
                    btn_freq_pulse <= '1'; 
                    freq_state <= freq_state + 1; 
                end if;
                
                btn_freq_prev <= btn_freq_level;
            end if;
        end if;
    end process;
    
    -- MUX para o FCW do 9º LED
    fcw_9_signal <= C_FCW_SELECT(to_integer(freq_state));
    
    -- CORREÇÃO 2: Lógica de atribuição do FCW movida para fora do port map
    Gen_FCW_Assign: for i in 0 to 7 generate
        all_nco_fcw(i) <= C_FCW_FIXED(i);
    end generate;
    all_nco_fcw(8) <= fcw_9_signal;

    --============= Processo 3: Geração Paralela de NCOs =============
    Gen_NCOs: for i in 0 to 8 generate
    begin
        NCO_inst : component nco
            generic map (
                C_PHASE_WIDTH => 8,  
                C_SINE_WITDH  => 16  
            )
            port map (
                rst     => rst_i,
                clk     => clk_i,
                enable  => nco_enable_tick, 
                
                -- CORREÇÃO 2: Agora usa o sinal pré-calculado
                fcw     => all_nco_fcw(i), 
                
                pcw     => (others => '0'),
                acw     => "11",
                sine    => sine_out(i)
            );
    end generate Gen_NCOs;
    
    --============= Processo 4: Geração Paralela de PWM =============
    Gen_PWMs: for i in 0 to 8 generate
    begin
        pwm_out(i) <= '1' when pwm_counter < unsigned(sine_out(i)) else '0';
    end generate Gen_PWMs;

    --============= Processo 5: MUX de Saída (Modo Normal vs Extremo) =============
    process(pwm_out, btn_extreme_level, extreme_blink_signal)
    begin
        if btn_extreme_level = '0' then -- Botão "extremo" está pressionado
            led_pwm_o <= (others => extreme_blink_signal);
        else
            led_pwm_o <= pwm_out;
        end if;
    end process;

end architecture;