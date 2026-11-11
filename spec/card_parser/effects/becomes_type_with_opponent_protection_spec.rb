# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{3}{G/W}{G/W}{G/W}: If ~ is a Soldier, it becomes a Kithkin Avatar with base power and toughness 7/8 and protection from each of your opponents.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Kithkin Ascender {G/W}\nCreature — Kithkin Soldier\n{3}{G/W}{G/W}{G/W}: If ~ is a Soldier, it becomes a Kithkin Avatar with base power and toughness 7/8 and protection from each of your opponents.\n4/5\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKithkinAscender)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:ascender) { ResolvePermanent("Parsed Kithkin Ascender", owner: p1) }

  def activate
    p1.add_mana(green: 6)
    p1.activate_ability(ability: ascender.activated_abilities.first) do |a|
      a.pay_mana(generic: { green: 3 }, green: 3)
    end
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "becomes a 7/8 Kithkin Avatar" do
    activate

    expect([ascender.power, ascender.toughness]).to eq([7, 8])
    expect(ascender.types).to include(Magic::Types::Creatures["Avatar"])
    expect(ascender.types).not_to include(Magic::Types::Creatures["Soldier"])
  end

  it "gains protection from the opponent's permanents but not its controller's" do
    activate
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    mine = ResolvePermanent("Grizzly Bears", owner: p1)

    expect(ascender.protected_from?(theirs)).to eq(true)
    expect(ascender.protected_from?(mine)).to eq(false)
  end

  it "has no protection before activating" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)

    expect(ascender.protected_from?(theirs)).to eq(false)
  end
end
