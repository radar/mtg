# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{1}{W}{B}, Sacrifice another creature: Exile target nonland permanent. Activate only if you have at least 10 life more than your starting life total.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Exiling Pilgrim {W}{B}\nLegendary Creature — Kor Cleric\n{1}{W}{B}, Sacrifice another creature: Exile target nonland permanent. Activate only if you have at least 10 life more than your starting life total.\n2/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExilingPilgrim)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:pilgrim) { ResolvePermanent("Parsed Exiling Pilgrim", owner: p1) }
  let!(:fodder) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:victim) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }

  def activate
    p1.add_mana(white: 2, black: 1)
    p1.activate_ability(ability: pilgrim.activated_abilities.first) do
      _1.pay_mana(generic: { white: 1 }, white: 1, black: 1).targeting(victim)
      _1.pay_sacrifice(fodder)
    end
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the target with 10 life more than the starting life total" do
    p1.gain_life(10)
    activate

    expect(victim.zone).to be_nil
    expect(game.exile.cards.map(&:name)).to include("Colossal Dreadmaw")
  end

  it "can't be activated with only 9 life more" do
    p1.gain_life(9)

    expect { activate }.to raise_error(Magic::IllegalAction)
    expect(p2.permanents.map(&:name)).to include("Colossal Dreadmaw")
  end
end
