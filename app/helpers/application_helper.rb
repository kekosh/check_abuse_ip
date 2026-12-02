# frozen_string_literal: true

module ApplicationHelper
  def status_badge_class(status)
    case status
    when "High Risk"
      "bg-red-100 text-red-800 border border-red-200"
    when "Suspicious"
      "bg-orange-100 text-orange-800 border border-orange-200"
    when "Low Risk"
      "bg-amber-100 text-amber-800 border border-amber-200"
    when "Clean"
      "bg-emerald-100 text-emerald-800 border border-emerald-200"
    when "Whitelisted"
      "bg-blue-100 text-blue-800 border border-blue-200"
    when "Private IP"
      "bg-slate-100 text-slate-700 border border-slate-200"
    when "Invalid IP"
      "bg-zinc-100 text-zinc-700 border border-zinc-300"
    else
      "bg-rose-100 text-rose-800 border border-rose-200"
    end
  end

  def summary_card_accent(status)
    case status
    when "High Risk"   then "border-l-4 border-l-red-500"
    when "Suspicious"  then "border-l-4 border-l-orange-500"
    when "Low Risk"    then "border-l-4 border-l-amber-400"
    when "Clean"       then "border-l-4 border-l-emerald-500"
    when "Whitelisted" then "border-l-4 border-l-blue-500"
    when "Private IP"  then "border-l-4 border-l-slate-400"
    when "Invalid IP"  then "border-l-4 border-l-zinc-400"
    else                    "border-l-4 border-l-rose-500"
    end
  end

  def run_status_label(status)
    {
      "pending"      => "待機中",
      "running"      => "照会中",
      "completed"    => "完了",
      "rate_limited" => "レート制限中断",
      "failed"       => "エラー"
    }.fetch(status, status)
  end

  def run_status_badge_class(status)
    case status
    when "pending"      then "bg-slate-100 text-slate-700"
    when "running"      then "bg-indigo-100 text-indigo-800"
    when "completed"    then "bg-emerald-100 text-emerald-800"
    when "rate_limited" then "bg-amber-100 text-amber-800"
    when "failed"       then "bg-red-100 text-red-800"
    else                     "bg-slate-100 text-slate-700"
    end
  end

  def score_bar_color(score)
    return "bg-slate-300" if score.nil?

    case score
    when 80..100 then "bg-red-600"
    when 20..79  then "bg-orange-500"
    when 1..19   then "bg-amber-400"
    else              "bg-emerald-500"
    end
  end

  def format_timestamp(time)
    return "-" if time.nil?

    time.strftime("%Y/%m/%d %H:%M:%S")
  end

  def nav_link_class(active)
    base = "px-3 py-2 rounded-md text-sm font-medium transition-colors"
    if active
      "#{base} bg-slate-800 text-white"
    else
      "#{base} text-slate-300 hover:bg-slate-800 hover:text-white"
    end
  end
end
