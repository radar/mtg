# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{R}: Until end of turn, another target Goblin you control gains flying and \"When ~ deals combat damage, sacrifice it.\"\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Dropkicker {2}{R}\nCreature — Goblin Warrior\n{R}: Until end of turn, another target Goblin you control gains flying and \"When this creature deals combat damage, sacrifice it.\"\n2/2\n"
  end
  let(:grunt_text) { "Parsed Goblin Grunt {R}\nCreature — Goblin\n2/1\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedDropkicker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    unless Magic::Cards.const_defined?(:ParsedGoblinGrunt)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(grunt_text)))
    end
  end

  let!(:bomber) { ResolvePermanent("Parsed Dropkicker", owner: p1) }
  let!(:grunt) { ResolvePermanent("Parsed Goblin Grunt", owner: p1) }
  let(:ability) { bomber.activated_abilities.first }

  def launch(target)
    p1.add_mana(red: 1)
    p1.activate_ability(ability:) { _1.pay_mana(red: 1).targeting(target) }
    game.stack.resolve!
  end

  def attack_with(attacker)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(attacker, target: p2)
    go_to_combat_damage!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "targets only another Goblin you control" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Parsed Goblin Grunt", owner: p2)

    expect(ability.valid_targets?(grunt)).to eq(true)
    expect(ability.valid_targets?(bomber)).to eq(false)
    expect(ability.valid_targets?(bears)).to eq(false)
    expect(ability.valid_targets?(theirs)).to eq(false)
  end

  it "gives the Goblin flying until end of turn" do
    launch(grunt)

    expect(grunt).to have_keyword(Magic::Cards::Keywords::FLYING)
    current_turn.end!
    current_turn.cleanup!
    expect(grunt).not_to have_keyword(Magic::Cards::Keywords::FLYING)
  end

  it "sacrifices the Goblin after it deals combat damage" do
    launch(grunt)
    attack_with(grunt)

    expect(p2.life).to eq(18)
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Goblin Grunt")
    expect(p1.creatures).not_to include(grunt)
  end

  it "doesn't sacrifice a Goblin that wasn't targeted" do
    attack_with(grunt)

    expect(p2.life).to eq(18)
    expect(p1.creatures).to include(grunt)
  end
end
