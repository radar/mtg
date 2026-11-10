# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::RevoltDamageIncrease do
  include_context "two player game"

  let(:text) do
    "Parsed Revolt Booster {1}{R}\nEnchantment\n" \
      "As long as a permanent left the battlefield under your control this turn, if a source you control would deal " \
      "noncombat damage to an opponent or a permanent an opponent controls, it deals that much damage plus 2 instead.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRevoltBooster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:booster) { ResolvePermanent("Parsed Revolt Booster", owner: p1) }

  def bolt_opponent
    p1.add_mana(red: 1)
    p1.cast(card: Card("Lightning Bolt").tap { p1.hand.add(_1) }) do |a|
      a.pay_mana(red: 1)
      a.targeting(p2)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds the extra damage once a permanent left the battlefield under your control this turn" do
    ResolvePermanent("Grizzly Bears", owner: p1).destroy!
    game.settle!
    bolt_opponent
    expect(p2.life).to eq(20 - 5)
  end

  it "adds nothing before any permanent has left" do
    bolt_opponent
    expect(p2.life).to eq(20 - 3)
  end
end
