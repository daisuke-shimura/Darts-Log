class LogsController < ApplicationController
  layout "logs"
  before_action :set_base_scopes
  before_action :set_r_values, only: [:histogram, :cumulative, :rayleigh]
  before_action :load_calendar, only: [:index]

  def index
    @darts_all = @base_darts
    @target_bull = @darts_all.where(target: "bull")
    @target_20 = @darts_all.where(target: "t20")
    @record_darts = @darts_all.where(game_round_id: nil)
    @record_rounds = @record_darts.distinct.count(:record_round_id)
    @game_darts = @darts_all.where(record_round_id: nil).joins(game_round: :game)
    @game_rounds = @game_darts.distinct.count(:game_round_id)
    @game = @game_darts.distinct.count(:game_id)
    @zero_one_darts = @game_darts.where(games: { kind: "zero_one" })
    @zero_one_games = @zero_one_darts.distinct.count(:game_id)
    @cricket_darts = @game_darts.where(games: { kind: "cricket" })
    @cricket_games = @cricket_darts.distinct.count(:game_id)
    @count_up_darts = @game_darts.where(games: { kind: "count_up" })
    @count_up_games = @count_up_darts.distinct.count(:game_id)
    @center_count_up_darts = @game_darts.where(games: { kind: "center_count_up" })
    @center_count_up_games = @center_count_up_darts.distinct.count(:game_id)
    @cricket_count_up_darts = @game_darts.where(games: { kind: "cricket_count_up" })
    @cricket_count_up_games = @cricket_count_up_darts.distinct.count(:game_id)
    @shoot_out_darts = @game_darts.where(games: { kind: "shoot_out" })
    @shoot_out_games = @shoot_out_darts.distinct.count(:game_id)
    @first_darts = @darts_all.where(number: 1)
    @second_darts = @darts_all.where(number: 2)
    @third_darts = @darts_all.where(number: 3)

    @target_groups = []
    @game_labels = {
      "zero_one" => {  label: "01",  color: "danger"},
      "cricket" => {  label: "CRICKET",  color: "primary"},
      "count_up" => {  label: "COUNT-UP",  color: "success"},
      "center_count_up" => {  label: "CENTER COUNT-UP",  color: "warning"},
      "cricket_count_up" => {  label: "CRICKET COUNT-UP",  color: "info"},
      "shoot_out" => {  label: "SHOOT OUT",  color: "dark"}
    }

    @selected_kinds = @game_labels.select do |key, _|
      params[:kinds]&.include?(key)
    end

    game_data = Dart.none
    record_data = Dart.none
  
    if params[:kinds].present?
      game_data = @base_darts
        .joins(game_round: :game)
        .where(
          games: {
            kind: params[:kinds]
          }
        )
    end
  
    if params[:record] == "1"
      record_data = @base_darts.joins(:record_round)
    end
  
    if params[:kinds].blank? && params[:record].blank?
      @darts_data = @base_darts
    elsif params[:kinds].present? && params[:record] == "1"
      id = game_data.ids | record_data.ids
      @darts_data = @base_darts.where(id: id)
    else
      @darts_data = game_data.presence || record_data
    end

    if params[:numbers].present?
      @darts_data = @darts_data.where(number: params[:numbers])
    end

    @darts_data = filter_by_time(@darts_data)

    # ======== ゾーン(覚醒)抽出機能 (ラウンド単位版) ========
    @darts_data = bull_late_window(@darts_data)

    if params[:targets].present?
      target_darts = []
      params[:targets].each_with_index do |target, index|

        color = params[:colors][index].presence || "red"
        darts = @darts_data.where(target: target)
  
        darts.each do |dart|
          dart.color = color
        end

        target_darts.concat(darts)
      end
      @darts_data = target_darts
    end

    unless @darts_data.blank?
      count = @darts_data.size.to_f
      x_avg = (@darts_data.sum { |d| d.x.to_f } / count).round(2)
      y_avg = (@darts_data.sum { |d| d.y.to_f } / count).round(2)
    
      @center = { x: x_avg, y: y_avg }
    end

    if params[:calc_variance] == "1"
      if @darts_data.present?
        calculator = RoundCalculator.new
        dartspoints = calculator.coordinateXY(@darts_data)
        variance_x, variance_y, covariance = calculator.variance(dartspoints)
  
        center_x2 = @center[:x] ** 2
        center_y2 = @center[:y] ** 2
        rayleigh_sigma = Math.sqrt(
          (center_x2 + center_y2 + variance_x + variance_y) / 2.0
        ).round(2)

        total = center_x2 + center_y2 + variance_x + variance_y

        bias_ratio = ((center_x2 + center_y2) / total * 100.0).round(2)
        vx_ratio = (variance_x / total * 100.0).round(2)
        vy_ratio = (variance_y / total * 100.0).round(2)

        @variance = {
          variance_x: variance_x,
          variance_y: variance_y,
          covariance: covariance,
          rayleigh_sigma: rayleigh_sigma,
          bias_ratio: bias_ratio,
          vx_ratio: vx_ratio,
          vy_ratio: vy_ratio
        }
      end
    end
  end

  def line_graph
    @recent_rounds = filter_by_time(
      @base_record_rounds.joins(:darts)
                      .where(darts: { target: "bull" })
                      .distinct
                      .order(created_at: :asc)
                    )

    # X軸のラベル（例: R1, R2...）
    @line_labels = @recent_rounds.map { |r| "R#{r.number}" }

    # HIT数
    @hit_data = @recent_rounds.map(&:hit)
    # 平均距離
    @grouping_data = @recent_rounds.map(&:gravity_distance_ave)

    # 重心のR
    @gravity_r_data = @recent_rounds.map do |round|
      Math.sqrt(
        round.gravity_center_x ** 2 +
        round.gravity_center_y ** 2
      ).round(2)
    end

    # X分散
    @variance_x_data = @recent_rounds.map(&:variance_x)

    # Y分散
    @variance_y_data = @recent_rounds.map(&:variance_y)

    @graph_data = [
      {
        label: "BULL数",
        data: @hit_data,
        color: "rgb(75, 192, 192)",
        axis: "hit"
      },
      {
        label: "平均距離",
        data: @grouping_data,
        color: "rgb(54, 162, 235)",
        axis: "distance"
      },
      {
        label: "重心のR",
        data: @gravity_r_data,
        color: "rgb(153, 102, 255)",
        axis: "gravity_r"
      },
      {
        label: "X分散",
        data: @variance_x_data,
        color: "rgb(255, 159, 64)",
        axis: "variance_x"
      },
      {
        label: "Y分散",
        data: @variance_y_data,
        color: "rgb(255, 205, 86)",
        axis: "variance_y"
      }
    ]
  end

  def histogram
    @data_type = params[:data_type] || "darts"
    
    @histogram_modes = {
        range: "幅43",
        exact: "実値",
        exact_r: "実値（R）"
      }

    if @data_type == "darts"
      @darts = filter_by_time(@base_darts.where(target: "bull"))

      mode = params[:histogram_mode] || "range"

      if mode == "exact"
        db_counts = @darts.group(:absolute_r).count
        histogram_data = @r_values.index_with { |val| db_counts[val] || 0 }
      elsif mode == "exact_r"
        db_counts = @darts.group(:index_r).count
        histogram_data = (0..69).index_with { |val| db_counts[val] || 0 }
      else 
        histogram_data = {
          "0〜42" => 0,
          "43〜85" => 0,
          "86〜128" => 0,
          "129〜171" => 0,
          "172〜214" => 0,
          "215〜257" => 0,
          "258〜300" => 0,
          "301〜343" => 0,
          "344〜386" => 0,
          "387〜431" => 0 #最後はちょっと多い
        }
      
        @darts.each do |dart|
          r = dart.absolute_r
    
          case r
          when 0..42
            histogram_data["0〜42"] += 1
          when 43..85
            histogram_data["43〜85"] += 1
          when 86..128
            histogram_data["86〜128"] += 1
          when 129..171
            histogram_data["129〜171"] += 1
          when 172..214
            histogram_data["172〜214"] += 1
          when 215..257
            histogram_data["215〜257"] += 1
          when 258..300
            histogram_data["258〜300"] += 1
          when 301..343
            histogram_data["301〜343"] += 1
          when 344..386
            histogram_data["344〜386"] += 1
          when 387..431
            histogram_data["387〜431"] += 1
          end
        end
      end

    elsif @data_type == "rounds"
      # 対象のラウンドデータを取得
      @recent_rounds = filter_by_time(
        @base_record_rounds.joins(:darts).where(darts: { target: "bull" }).distinct
      )
      
      # 何の指標をヒストグラムにするか (hit, distance, gravity_r)
      @metric = params[:metric] || "hit"

      if @metric == "hit"
        # 【BULL数の分布】
        db_counts = @recent_rounds.group(:hit).count
        histogram_data = {
          "0本" => db_counts[0] || 0,
          "1本" => db_counts[1] || 0,
          "2本" => db_counts[2] || 0,
          "3本" => db_counts[3] || 0
        }

      elsif ["distance", "gravity_r", "variance_x", "variance_y"].include?(@metric)
        default_widths = {
          "distance"   => 10,
          "gravity_r"  => 10,
          "variance_x" => 100,
          "variance_y" => 100
        }

        step = params[:bin_width].presence&.to_i || default_widths[@metric]
        histogram_data = {}

        values = @recent_rounds.filter_map do |round|
          case @metric
          when "distance"   then round.gravity_distance_ave&.to_f
          when "gravity_r"
            if round.gravity_center_x && round.gravity_center_y
              Math.sqrt(round.gravity_center_x ** 2 + round.gravity_center_y ** 2)
            end
          when "variance_x" then round.variance_x&.to_f
          when "variance_y" then round.variance_y&.to_f
          end
        end

        if values.present?
          # ② 実際のデータの「最大値」を取得
          actual_max = values.max
          
          max_bin_start = (actual_max / step).floor * step
          
          # limit_bins = 100
          # if (max_bin_start / step) > limit_bins
          #   max_bin_start = step * limit_bins
          # end

          (0..max_bin_start).step(step) do |s|
            label = s >= max_bin_start ? "#{max_bin_start}以上" : "#{s}〜#{s + step - 1}"
            histogram_data[label] = 0
          end

          values.each do |val|
            bin = (val / step).floor * step
            
            # 上限を超えたハズレ値は一番最後の帯（〇〇以上）に入れる
            bin = max_bin_start if bin >= max_bin_start
            
            label = bin >= max_bin_start ? "#{max_bin_start}以上" : "#{bin}〜#{bin + step - 1}"
            histogram_data[label] += 1
          end
        end
      end
    end
    @bar_labels = histogram_data.keys
    @bar_data = histogram_data.values
  end

  def cumulative
    @users = User.all
    @modes = {
      absolute_r: "直径",
      index_r: "R"
    }

    mode = params[:mode].presence || "absolute_r"
    column = mode == "index_r" ? :index_r : :absolute_r
    @bar_labels = mode == "index_r" ? (0..69).to_a : @r_values

    # experience と同じユーザー選択（未選択時は全員）
    selected_user_ids = params[:user_ids].presence || @users.pluck(:id)
    target_users = @users.where(id: selected_user_ids)

    @total_darts_count = 0

    @datasets = target_users.map.with_index do |user, index|
      # ユーザーごと・conditionごとに RecordRound + Game の bull ダーツを取得
      rounds = RecordRound.where(user_id: user.id)

      if params[:conditions].present?
        rounds = rounds.where(condition: params[:conditions])
      end

      user_darts = Dart.where(record_round_id: rounds.select(:id), target: "bull")
      user_darts = filter_by_time(user_darts)

      # 累積分布関数の計算
      values = user_darts.pluck(column).compact
      n = values.size
      @total_darts_count += n

      counts = values.tally
      cumulative_sum = 0
      data = if n > 0
               @bar_labels.map do |r|
                 cumulative_sum += counts[r] || 0
                 (cumulative_sum.to_f / n).round(4)
               end
             else
               []
             end

      {
        label: user.initial.present? ? "#{user.initial}氏" : user.name,
        color: GRAPH_COLORS[user.id - 1],
        data: data
      }
    end
  end

  def experience
    @users = User.all

    # 1. 既存のベースとなるラウンド絞り込み（ターゲット: bull）
    base_rounds = @base_record_rounds.unscope(where: :condition)
                                     .joins(:darts)
                                     .where(darts: { target: "bull" })
                                     .distinct
    
    if params[:conditions].present?
      base_rounds = base_rounds.where(condition: params[:conditions])
    end

    # 2. 既存の日付・回数などのフィルターを全体に適用
    filtered_base_rounds = filter_by_time(base_rounds)
    @recent_rounds = filtered_base_rounds

    # 3. フィルターで選択されたユーザーの取得（未選択または全選択の場合は全員）
    selected_user_ids = params[:user_ids].presence || @users.pluck(:id)
    target_users = @users.where(id: selected_user_ids)

    metrics = [
      {
        label: "平均距離",
        extractor: ->(r) { r.gravity_distance_ave&.to_f }
      },
      {
        label: "重心のR",
        extractor: ->(r) {
          return nil if r.gravity_center_x.nil? || r.gravity_center_y.nil?
          Math.sqrt(r.gravity_center_x**2 + r.gravity_center_y**2).round(2)
        }
      },
      {
        label: "X分散",
        extractor: ->(r) { r.variance_x&.to_f }
      },
      {
        label: "Y分散",
        extractor: ->(r) { r.variance_y&.to_f }
      }
    ]

    @experience_graphs = metrics.map do |metric|
      # 選択されたユーザーごとにデータを集計
      datasets = target_users.map.with_index do |user, user_index|
        # 既存フィルター済みのデータから、さらにユーザーごとに絞り込む
        user_rounds = filtered_base_rounds.where(user_id: user.id)
        values = user_rounds.filter_map(&metric[:extractor])

        # 経験分布関数の計算
        counts = values.tally.sort_by { |value, _| value }
        n = values.size
        cumulative = 0
        data = counts.map do |value, count|
          cumulative += count
          { x: value, y: n > 0 ? (cumulative.to_f / n).round(4) : 0 }
        end

        {
          label: user.initial.present? ? "#{user.initial}氏" : user.name,
          color: GRAPH_COLORS[user.id - 1],
          data: data
        }
      end

      {
        label: metric[:label],
        datasets: datasets
      }
    end
  end

  def rayleigh
    cumulative_data = set_cumulative_data

    @modes = {
      absolute_r: "直径",
      index_r: "R"
    }

    mode = params[:mode] || "absolute_r"
    if mode == "index_r"
      rayleigh_data = cumulative_data.map do |r, f|
        next if f >= 1.0
    
        [
          r ** 2,
          -Math.log(1 - f)
        ]
      end.compact.to_h
    else
      rayleigh_data = cumulative_data.map do |r, f|
        next if f >= 1.0
    
        radius = r / 2.0
        [
          radius ** 2,
          -Math.log(1 - f)
        ]
      end.compact.to_h
    end

    @bar_labels = rayleigh_data.keys
    @bar_data = rayleigh_data.values
  end

  def state_transition
    @recent_rounds = filter_by_time(
      @base_record_rounds.joins(:darts)
      .where(darts: { target: "bull" })
      .distinct
      .order(created_at: :asc)
    )

    states_frow = []
    @patterns = {
      "000" => 0,
      "100" => 0,
      "010" => 0,
      "001" => 0,
      "110" => 0,
      "101" => 0,
      "011" => 0,
      "111" => 0
    }
    @recent_rounds.each do |round|
      state = ["0","0","0"]

      round.darts.each do |dart|
        state[dart.number - 1] = "1" if dart.segment == 50
      end

      states_frow << state.join
      @patterns[state.join] += 1
    end

    @states = %w[
      000
      100
      010
      001
      110
      101
      011
      111
    ]

    @transitions = {}

    @states.each do |from|
      @states.each do |to|
        @transitions[[from, to]] = 0
      end
    end

    states_frow.each_cons(2) do |from, to|
      @transitions[[from, to]] += 1
    end

    @max_transition = @transitions.values.max
    @second_max_transition = @transitions.values.uniq.max(2)[1]

    center_x = 400
    center_y = 275
    radius = 225
  
    angles = {
      "000" => 0,   "110" => 45,  "101" => 90,  "011" => 135,
      "111" => 180, "001" => 225, "010" => 270, "100" => 315
    }
  
    @positions = angles.transform_values do |degree|
      radian = degree * Math::PI / 180
      x = (center_x + radius * Math.sin(radian)).round
      y = (center_y - radius * Math.cos(radian)).round
      
      angle = Math.atan2(y - center_y, x - center_x)
  
      { x: x, y: y, angle: angle }
    end
  end


  private
  GRAPH_COLORS = [
    "rgb(54, 162, 235)",
    "rgb(25, 55, 130)",
    "rgb(30, 100, 190)",
    "rgb(100, 200, 255)",
    "rgb(255, 159, 64)",
    "rgb(75, 192, 100)",
    "rgb(255, 205, 86)",
    "rgb(153, 102, 255)",
    "rgb(255, 99, 180)"
  ].freeze

  def set_base_scopes
    @users = User.all

    # 1. ユーザー選択（未選択時は全員）
    if params[:user_id].present?
      @base_record_rounds = RecordRound.where(user_id: params[:user_id])
      @base_games = Game.where(user_id: params[:user_id])
    else
      @base_record_rounds = RecordRound.all
      @base_games = Game.all
    end

    # 2. 条件（condition）の取得
    @target_condition = params[:condition].presence || current_condition || "normal"

    # 3. 取得した条件で @base_record_rounds と @base_games を絞り込む
    if @target_condition.present? && @target_condition != ""
      @base_record_rounds = @base_record_rounds.where(condition: @target_condition)
      @base_games = @base_games.where(condition: @target_condition)
    end
    @base_darts = Dart.where(record_round_id: @base_record_rounds.select(:id))
                      .or(Dart.where(game_round_id: GameRound.where(game_id: @base_games.select(:id))))
  end

  def set_r_values
    @r_values = [
      0, 8, 15, 24, 29, 34, 40, 52, 58, 64, 69, 74, 77, 79, 82, 84, 87, 
      89, 92, 95, 97, 100, 102, 105, 107, 111, 112, 117, 122, 128, 133, 
      138, 144, 149, 155, 161, 166, 172, 177, 183, 189, 195, 201, 206, 
      219, 225, 231, 236, 241, 257, 262, 267, 272, 277, 283, 288, 293, 
      299, 304, 310, 316, 321, 326, 332, 337, 342, 348, 363, 369, 374, 
      380, 386, 401, 407, 413, 419, 425, 431
    ]
  end

  def set_cumulative_data
    @darts = filter_by_time(@base_darts.where(target: "bull"))
    # @darts = Dart.where(target: "bull")
    n = @darts.count
    cumulative = 0.0

    mode = params[:mode] || "absolute_r"
    if mode == "index_r"
      db_counts = @darts.group(:index_r).count
      cumulative_data = (0..69).index_with do |r|
        count = db_counts[r] || 0
        cumulative += count
        cumulative.to_f / n
      end
    else
      db_counts = @darts.group(:absolute_r).count
      cumulative_data = @r_values.index_with do |r|
        count = db_counts[r] || 0
        cumulative += count
        cumulative.to_f / n
      end
    end

    return cumulative_data
  end

  def filter_by_time(scope)
    table = scope.model.table_name

    if params[:day_from].present?
      scope = scope.where(
        "#{table}.created_at >= ?",
        Date.parse(params[:day_from]).beginning_of_day
      )
    end
  
    if params[:day_to].present?
      scope = scope.where(
        "#{table}.created_at <= ?",
        Date.parse(params[:day_to]).end_of_day
      )
    end
  
    if params[:recent].present?
      scope = scope.order("#{table}.created_at DESC")
                   .limit(params[:recent].to_i)
    end
  
    scope
  end

  def load_calendar
    if params[:month].present?
      @target_month = Date.strptime(params[:month], "%Y-%m")
    else
      @target_month = Date.current
    end
    @start_date = @target_month.beginning_of_month
    @end_date   = @target_month.end_of_month
    start_day = @start_date.beginning_of_week(:sunday)
    end_day = @end_date.end_of_week(:sunday)
    @calendar_dates = (start_day..end_day).to_a

    cache_key = "calendar/#{@target_month.strftime('%Y-%m')}/user_#{params[:user_id]}/cond_#{@target_condition}"

    @daily_darts = Rails.cache.fetch(cache_key, expires_in: 1.hour) do
      @base_darts.select(:created_at, :target, :segment)
                 .where(created_at: start_day.beginning_of_day..end_day.end_of_day)
                 .group_by { |dart| dart.created_at.to_date }
    end
  end

  def bull_late_window(darts_data)
    if params[:streak_window].present? && params[:streak_rate].present?
      window_size = params[:streak_window].to_i
      
      target_rate = params[:streak_rate].to_f 
      target_rate = target_rate / 100.0 if target_rate > 1.0 

      target_hits = (window_size * 3 * target_rate).round
      matched_round_ids = []

      # 時系列順に取得
      # ※ current_user 等でユーザーごとの履歴に絞る設定があればここに追記してください
      rounds = @base_record_rounds.order(created_at: :asc).to_a

      # スライディングウィンドウで合致する区間を探す
      rounds.each_cons(window_size) do |chunk|
        current_hits = chunk.sum(&:hit)
        
        # 目標hit数に達している（または以上）の区間を採用
        if current_hits >= target_hits
          matched_round_ids.concat(chunk.map(&:id))
        end
      end

      # 重複するラウンドIDを排除
      matched_round_ids.uniq!

      # 取得した調子の良いラウンドID群を使って、darts_data をさらに絞り込む
      return darts_data.where(record_round_id: matched_round_ids)
    end

    # パラメーターが無い場合はそのまま返す
    darts_data
  end
end
