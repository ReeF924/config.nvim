-- debug.lua
return {

  'mfussenegger/nvim-dap',
  dependencies = {
    -- Creates a beautiful debugger UI
    'rcarriga/nvim-dap-ui',

    -- Required dependency for nvim-dap-ui
    'nvim-neotest/nvim-nio',

    -- Installs the debug adapters for you
    'mason-org/mason.nvim',
    'jay-babu/mason-nvim-dap.nvim',
  },
  keys = {
    {
      '<F1>',
      function()
        require('dap').step_into()
      end,
      desc = 'Debug: Step Into',
    },
    {
      '<F2>',
      function()
        require('dap').step_over()
      end,
      desc = 'Debug: Step Over',
    },
    {
      '<F3>',
      function()
        require('dap').step_out()
      end,
      desc = 'Debug: Step Out',
    },
    {
      '<F4>',
      function()
        require('dap').terminate()
        require('dapui').close()
        -- This ensures the internal state is cleared even if the process is a zombie
        require('dap').disconnect { terminateDebuggee = true }
      end,
      desc = 'Debug: Stop and Close UI',
    },
    {
      '<F5>',
      function()
        local dap = require 'dap'
        -- If a session is already active, just continue
        if dap.session() then
          dap.continue()
          return
        end

        -- Otherwise, find and run the Development config automatically
        local ft = vim.bo.filetype
        local configs = dap.configurations[ft]
        if configs then
          for _, config in ipairs(configs) do
            if config.name == 'Launch TypeScript File (Development)' then
              dap.run(config)
              return
            end
          end
        end

        -- Fallback if specific name isn't found
        dap.continue()
      end,
      desc = 'Debug: Start Development / Continue',
    },
    {
      '<F6>',
      function()
        local dap = require 'dap'
        -- 1. Ensure configurations are loaded for the current filetype
        local ft = vim.bo.filetype
        local configs = dap.configurations[ft]

        if not configs then
          print('No debug configurations found for ' .. ft)
          return
        end

        -- 2. Find the specific config by name
        local target = nil
        for _, config in ipairs(configs) do
          if config.name == 'Launch TypeScript File (Production)' then
            target = config
            break
          end
        end

        -- 3. Run it specifically, or fallback to standard continue if not found
        if target then
          dap.run(target)
        else
          print 'Production config not found! Falling back to standard menu...'
          dap.continue()
        end
      end,
      desc = 'Debug: Run Production (NODE_ENV=production)',
    },
    {
      '<leader>db',
      function()
        require('dap').toggle_breakpoint()
      end,
      desc = 'Debug: Toggle Breakpoint',
    },
    {
      '<leader>dB',
      function()
        require('dap').set_breakpoint(vim.fn.input 'Breakpoint condition: ')
      end,
      desc = 'Debug: Set Breakpoint',
    },
    -- Toggle to see last session result. Without this, you can't see session output in case of unhandled exception.
    {
      '<F7>',
      function()
        require('dapui').toggle()
      end,
      desc = 'Debug: See last session result.',
    },
  },

  config = function()
    -- Custom function to toggle between Console and Scopes
    local dap = require 'dap'
    local dapui = require 'dapui'

    require('mason-nvim-dap').setup {
      -- Makes a best effort to setup the various debuggers with
      -- reasonable debug configurations
      automatic_installation = true,

      -- You can provide additional configuration to the handlers,
      -- see mason-nvim-dap README for more information
      handlers = {},

      -- You'll need to check that you have the required things installed
      -- online, please don't ask me how to install them :)
      ensure_installed = {
        -- Update this to ensure that you have the debuggers for the langs you want
        'codelldb',
        'js-debug-adapter',
        'netcoredbg',
        'debugpy',
      },
    }

    dap.adapters.codelldb = {
      type = 'server',
      port = '${port}',
      executable = {
        -- We use absolute path expansion to be safe
        command = vim.fn.expand '$HOME' .. '/.local/share/nvim/mason/bin/codelldb',
        args = { '--port', '${port}' },
      },
    }

    dap.adapters.coreclr = {
      type = 'executable',
      command = vim.fn.expand '$HOME' .. '/.local/share/nvim/mason/bin/netcoredbg',
      args = { '--interpreter=vscode' },
    }

    -- Adapter configuration for Node/JS/TS
    -- NOTE: typecript files have to have "sourceMap": true in tsconfig.json
    if not dap.adapters['pwa-node'] then
      dap.adapters['pwa-node'] = {
        type = 'server',
        host = 'localhost',
        port = '${port}',
        executable = {
          command = 'node',
          -- This path is where Mason installs the js-debug-adapter
          args = {
            vim.fn.stdpath 'data' .. '/mason/packages/js-debug-adapter/js-debug/src/dapDebugServer.js',
            '${port}',
          },
        },
      }
    end

    -- Python debug adapter
    dap.adapters.debugpy = {
      type = 'executable',
      command = vim.fn.expand '$HOME' .. '/.local/share/nvim/mason/packages/debugpy/venv/bin/python',
      args = { '-m', 'debugpy.adapter' },
    }

    -- Custom function to toggle between Console and Scopes
    local function toggle_console_scopes()
      local wins = vim.api.nvim_tabpage_list_wins(0)
      local console_win = nil
      local scopes_win = nil

      for _, win in ipairs(wins) do
        local buf = vim.api.nvim_win_get_buf(win)
        local name = vim.api.nvim_buf_get_name(buf)
        if name:match 'DAP Console' then
          console_win = win
        end
        if name:match 'DAP Scopes' then
          scopes_win = win
        end
      end

      -- If we are in the console, go to scopes. If in scopes, go to console.
      local cur_win = vim.api.nvim_get_current_win()
      if cur_win == console_win and scopes_win then
        vim.api.nvim_set_current_win(scopes_win)
      elseif cur_win == scopes_win and console_win then
        vim.api.nvim_set_current_win(console_win)
      elseif console_win then
        vim.api.nvim_set_current_win(console_win)
      end

      -- Optional: Maximize the current window to "hide" the other
      vim.cmd 'vertical resize' -- Reset sizes
      vim.cmd 'resize'
      -- If you want it to truly "hide" the other, you can use:
      -- vim.api.nvim_win_set_height(0, 15)
    end
    -- Dap UI setup
    -- For more information, see |:help nvim-dap-ui|
    dapui.setup {
      layouts = {
        {
          elements = {
            -- Elements for the left sidebar
            { id = 'stacks', size = 0.25 },
            { id = 'breakpoints', size = 0.25 },
            { id = 'repl', size = 0.5 },
          },
          size = 40, -- This makes the left sidebar 40 columns wide
          position = 'left',
        },
        {
          elements = {
            { id = 'scopes', size = 0.5 },
            { id = 'watches', size = 0.25 },
            { id = 'output', size = 0.25 },
          },
          size = 16,
          position = 'bottom',
        },
      },

      -- Set icons to characters that are more likely to work in every terminal.
      --    Feel free to remove or use ones that you like more! :)
      --    Don't feel like these are good choices.
      icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
      controls = {
        icons = {
          pause = '⏸',
          play = '▶',
          step_into = '⏎',
          step_over = '⏭',
          step_out = '⏮',
          step_back = 'b',
          run_last = '▶▶',
          terminate = '⏹',
          disconnect = '⏏',
        },
      },
    }

    dap.configurations.cpp = {
      {
        -- WARN: if this name is changed, it must be changed in the keys array too
        name = 'Launch file',
        type = 'codelldb',
        request = 'launch',
        program = function()
          return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/', 'file')
        end,
        console = 'integratedTerminal',
        cwd = '${workspaceFolder}',
        stopOnEntry = false,
        setupCommands = {
          {
            text = '-enable-pretty-printing',
            description = 'enable pretty printing',
            ignoreFailures = false,
          },
        },
      },
      {
        -- WARN: if this name is changed, it must be changed in the keys array too
        name = 'Launch with Stdin Redirection',
        type = 'codelldb',
        request = 'launch',
        program = function()
          return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/', 'file')
        end,
        cwd = '${workspaceFolder}',
        stopOnEntry = false,
        stdio = function()
          local input_file = vim.fn.input('Path to input file: ', vim.fn.getcwd() .. '/', 'file')
          if input_file ~= '' and input_file ~= vim.fn.getcwd() .. '/' then
            return { input_file, nil, nil }
          end
          return nil
        end,
        console = 'integratedTerminal',
      },
    }

    local function dotnet_build_and_get_dll()
      vim.notify('Running dotnet build...', vim.log.levels.INFO)

      local build = vim.system({ 'dotnet', 'build' }, { text = true, cwd = vim.fn.getcwd() }):wait()

      if build.code ~= 0 then
        vim.notify('dotnet build failed:\n' .. (build.stderr ~= '' and build.stderr or build.stdout), vim.log.levels.ERROR)
      else
        vim.notify('Build succeeded', vim.log.levels.INFO)
      end

      local dlls = vim.fn.globpath(vim.fn.getcwd(), '**/bin/**/*.dll', false, true)
      dlls = vim.tbl_filter(function(p)
        return not p:match '[/\\]obj[/\\]' and not p:match '[/\\]ref[/\\]'
      end, dlls)
      table.sort(dlls)

      local default = dlls[1] or (vim.fn.getcwd() .. '/bin/Debug/')

      return vim.fn.input('Path to dll: ', default, 'file')
    end

    dap.configurations.cs = {
      {
        name = 'Launch file',
        type = 'coreclr',
        request = 'launch',
        program = dotnet_build_and_get_dll,
        cwd = '${workspaceFolder}',
      },
      {
        name = 'Attach to Process',
        type = 'coreclr',
        request = 'attach',
        processId = require('dap.utils').pick_process,
      },
    }

    local js_config = {
      {
        type = 'pwa-node',
        request = 'launch',
        name = 'Launch Current File (Node.js)',
        program = '${file}',
        cwd = '${workspaceFolder}',
        sourceMaps = true,
        protocol = 'inspector',
        console = 'integratedTerminal',
      },
      {
        type = 'pwa-node',
        request = 'attach',
        name = 'Attach to Process',
        processId = require('dap.utils').pick_process,
        cwd = '${workspaceFolder}',
      },
    }

    local ts_config = {
      {
        type = 'pwa-node',
        request = 'launch',
        name = 'Launch TypeScript File (Development)',
        runtimeExecutable = 'ts-node',
        program = '${file}',
        cwd = '${workspaceFolder}',
        sourceMaps = true,
        protocol = 'inspector',
        console = 'integratedTerminal',
        runtimeArgs = {
          '--compiler-options',
          '{"sourceMap":true}',
        },
        env = {
          NODE_ENV = 'development',
        },
      },
      {
        type = 'pwa-node',
        request = 'launch',
        name = 'Launch TypeScript File (Production)',
        runtimeExecutable = 'ts-node',
        program = '${file}',
        cwd = '${workspaceFolder}',
        sourceMaps = true,
        protocol = 'inspector',
        console = 'integratedTerminal',
        runtimeArgs = {
          '--compiler-options',
          '{"sourceMap":true}',
        },
        env = {
          NODE_ENV = 'production',
        },
      },
      {
        type = 'pwa-node',
        request = 'attach',
        name = 'Attach to Process',
        processId = require('dap.utils').pick_process,
        cwd = '${workspaceFolder}',
      },
    }

    -- Apply the config to the relevant filetypes
    dap.configurations.javascript = js_config
    dap.configurations.typescript = ts_config

    -- Support C and Rust too since they use the same debugger
    dap.configurations.c = dap.configurations.cpp
    dap.configurations.rust = dap.configurations.cpp

    -- Python debug configurations
    -- Remembers the last manually picked file for the current nvim session
    local python_last_program = nil

    local function python_pick_program()
      local path = vim.fn.input('Path to Python file: ', python_last_program or '', 'file')
      if path == '' then
        path = python_last_program
      end
      if not path or path == '' then
        vim.notify('No file selected', vim.log.levels.WARN)
        return dap.ABORT
      end
      python_last_program = path
      return vim.fn.fnamemodify(path, ':p')
    end

    dap.configurations.python = {
      {
        type = 'debugpy',
        request = 'launch',
        name = 'Launch File',
        program = '${file}',
        cwd = '${workspaceFolder}',
        justMyCode = false,
      },
      {
        type = 'debugpy',
        request = 'launch',
        name = 'Launch File (Choose Path)',
        program = python_pick_program,
        cwd = '${workspaceFolder}',
        justMyCode = false,
      },
      {
        type = 'debugpy',
        request = 'attach',
        name = 'Attach to Process',
        processId = require('dap.utils').pick_process,
        cwd = '${workspaceFolder}',
      },
      {
        type = 'debugpy',
        request = 'launch',
        name = 'Launch with Arguments',
        program = '${file}',
        cwd = '${workspaceFolder}',
        justMyCode = false,
        args = function()
          local args_str = vim.fn.input 'Enter arguments (space separated): '
          if args_str and args_str ~= '' then
            return vim.split(args_str, ' ')
          end
          return {}
        end,
      },
    }
-- Scala debugging is provided through Metals.
    dap.configurations.scala = {
      {
        type = 'scala',
        request = 'launch',
        name = 'Run or Test Current File',
        metals = {
          runType = 'runOrTestFile',
        },
      },
      {
        type = 'scala',
        request = 'launch',
        name = 'Test Target',
        metals = {
          runType = 'testTarget',
        },
      },
    }

-- Scala DAP configuration omitted: install scala-debug-adapter manually and add adapter config if needed

    -- Define DAP highlight groups first
    vim.api.nvim_set_hl(0, 'DapBreakpoint', { fg = '#993939', bg = '#31353f' })
    vim.api.nvim_set_hl(0, 'DapLogPoint', { fg = '#61afef', bg = '#31353f' })
    vim.api.nvim_set_hl(0, 'DapStopped', { fg = '#98c379', bg = '#31353f', bold = true })

    -- Define DAP breakpoint signs
    vim.fn.sign_define('DapBreakpoint', { text = '', texthl = 'DapBreakpoint', linehl = '', numhl = 'DapBreakpoint' })
    vim.fn.sign_define('DapBreakpointCondition', { text = '', texthl = 'DapBreakpoint', linehl = '', numhl = 'DapBreakpoint' })
    vim.fn.sign_define('DapBreakpointRejected', { text = '', texthl = 'DapBreakpoint', linehl = '', numhl = 'DapBreakpoint' })
    vim.fn.sign_define('DapLogPoint', { text = '', texthl = 'DapLogPoint', linehl = '', numhl = 'DapLogPoint' })
    vim.fn.sign_define('DapStopped', {
      text = '',
      texthl = 'DapStopped',
      linehl = 'DapStopped',
      numhl = 'DapStopped',
    })

    dap.listeners.after.event_initialized['dapui_config'] = dapui.open
    dap.listeners.before.event_terminated['dapui_config'] = dapui.close
    dap.listeners.before.event_exited['dapui_config'] = dapui.close
  end,
}
