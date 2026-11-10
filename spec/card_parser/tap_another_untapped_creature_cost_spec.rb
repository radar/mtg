# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed '{1}, {T}, Tap another untapped creature you control: Tap target creature an opponent controls.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Trapper {2}{U}\nCreature — Merfolk\n{1}, {T}, Tap another untapped creature you control: Tap target creature an opponent controls.\n2/3\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:trapper) { ResolvePermanent("Parsed Trapper", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def activate(tapped)
    p1.add_mana(generic: 1)
    p1.activate_ability(ability: trapper.activated_abilities.first) do |a|
      a.pay_mana(generic: { generic: 1 })
      a.pay_multi_tap([tapped])
      a.targeting(theirs)
    end
  end

  it "taps another creature as a cost and taps the target" do
    activate(bears)
    game.stack.resolve!

    expect(trapper).to be_tapped
    expect(bears).to be_tapped
    expect(theirs).to be_tapped
  end

  it "can't tap the source itself for the cost" do
    expect { activate(trapper) }.to raise_error(/Tap exactly 1/)
  end
end
