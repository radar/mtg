# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{1}, Sacrifice another creature: You gain life equal to the sacrificed creature's toughness.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Pilgrim {W}{B}\nLegendary Creature — Kor Cleric\nDeathtouch\n{1}, Sacrifice another creature: You gain life equal to the sacrificed creature's toughness.\n2/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPilgrim)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:pilgrim) { ResolvePermanent("Parsed Pilgrim", owner: p1) }
  let(:ability) { pilgrim.activated_abilities.first }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gains life equal to the sacrificed creature's toughness" do
    wall = ResolvePermanent("Wall Of Runes", owner: p1) # 0/4
    game.skip_choice! # its enters-the-battlefield scry
    p1.add_mana(white: 1)
    p1.activate_ability(ability:) { _1.pay_mana(generic: { white: 1 }).pay_sacrifice(wall) }
    game.stack.resolve!

    expect(p1.life).to eq(24)
    expect(p1.graveyard.cards.map(&:name)).to include("Wall of Runes")
  end

  it "can't sacrifice itself" do
    p1.add_mana(white: 1)
    expect { p1.activate_ability(ability:) { _1.pay_mana(generic: { white: 1 }).pay_sacrifice(pilgrim) } }
      .to raise_error(Magic::Costs::SacrificeAnother::SourceSacrificed)
  end
end
