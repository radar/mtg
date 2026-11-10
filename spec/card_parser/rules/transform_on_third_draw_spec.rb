# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you draw your third card in a turn, exile ~, then return her to the battlefield transformed under her owner's control." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Student {U}
      Legendary Creature — Moonfolk Wizard
      When you draw your third card in a turn, exile ~, then return her to the battlefield transformed under her owner's control.
      0/3
      ----
      Parsed Scholar
      Color Indicator: Blue
      Legendary Creature — Moonfolk Wizard
      3/3
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedStudent)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:student) { ResolvePermanent("Parsed Student", owner: p1) }

  def names = p1.creatures.map(&:name)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "transforms on its controller's third draw of the turn" do
    draws = current_turn.events.count { _1.is_a?(Magic::Events::CardDraw) && _1.player == p1 }
    (2 - draws).times { p1.draw! }
    game.settle!
    expect(names).to eq(["Parsed Student"])

    p1.draw!
    game.settle!
    expect(names).to eq(["Parsed Scholar"])
  end

  it "ignores the opponent's third draw" do
    3.times { p2.draw! }
    game.settle!

    expect(names).to eq(["Parsed Student"])
  end
end
