# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Game, "combat as questions -- whole attacks, whole blocks, damage division" do
  include_context "two player game"

  before { go_to_main_phase! }

  def to_declare_attackers!
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
  end

  def attack_with(*attackers)
    to_declare_attackers!
    attackers.each { |attacker| p1.declare_attacker(attacker: attacker, target: p2) }
    current_turn.attackers_declared!
  end

  def blocks_question(action) = action.next_question

  describe Magic::Actions::DeclareAttackers do
    it "asks one Assign question with the creatures that could attack and what they could attack" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      sick = ResolvePermanent("Grizzly Bears", owner: p1, summoning_sick: true)
      to_declare_attackers!

      action = Magic::Actions::DeclareAttackers.new(game: game, player: p1)
      question = action.next_question

      expect(question).to be_a(Magic::Questions::Assign)
      expect(question.id).to eq(:attackers)
      expect(question.options).to eq([bears])
      expect(question.options).not_to include(sick)
      expect(question.choices).to eq([p2])
    end

    it "declares every attacker in the answer" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      dreadmaw = ResolvePermanent("Colossal Dreadmaw", owner: p1)
      to_declare_attackers!

      p1.declare_attackers(bears => p2, dreadmaw => p2)

      expect(current_turn.attacking?(bears)).to be(true)
      expect(current_turn.attacking?(dreadmaw)).to be(true)
    end

    it "rejects an attack that leaves out a creature that must attack, and declares nothing" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      forced = ResolvePermanent("Colossal Dreadmaw", owner: p1)
      forced.must_attack_this_turn!
      to_declare_attackers!

      expect { p1.declare_attackers(bears => p2) }
        .to raise_error(Magic::InvalidAnswer, /Colossal Dreadmaw attacks each combat if able/)
      expect(current_turn.attacking?(bears)).to be(false)
    end

    it "accepts the attack once the forced creature is in it" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      forced = ResolvePermanent("Colossal Dreadmaw", owner: p1)
      forced.must_attack_this_turn!
      to_declare_attackers!

      p1.declare_attackers(bears => p2, forced => p2)

      expect(current_turn.attacking?(forced)).to be(true)
      expect { current_turn.attackers_declared! }.not_to raise_error
    end

    it "rejects a creature that can't attack alone attacking alone" do
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      allow(bears).to receive(:cant_attack_alone?).and_return(true)
      to_declare_attackers!

      expect { p1.declare_attackers(bears => p2) }.to raise_error(Magic::InvalidAnswer, /can't attack alone/)
    end

    it "is offered by legal_actions until it has been made" do
      ResolvePermanent("Grizzly Bears", owner: p1)
      to_declare_attackers!

      expect(game.legal_actions(p1).grep(Magic::Actions::DeclareAttackers).size).to eq(1)

      p1.declare_attackers({})

      expect(game.legal_actions(p1).grep(Magic::Actions::DeclareAttackers)).to be_empty
    end
  end

  describe Magic::Actions::DeclareBlockers do
    it "asks one Assign question with the creatures that could block and the attackers" do
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      attack_with(attacker)
      blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      tapped = ResolvePermanent("Grizzly Bears", owner: p2)
      tapped.tap!

      question = Magic::Actions::DeclareBlockers.new(game: game, player: p2).next_question

      expect(question).to be_a(Magic::Questions::Assign)
      expect(question.id).to eq(:blocks)
      expect(question.options).to eq([blocker])
      expect(question.choices).to eq([attacker])
    end

    context "with a menace attacker" do
      let(:attacker) do
        ResolvePermanent("Grizzly Bears", owner: p1).tap do |bears|
          bears.grant_keyword(Magic::Cards::Keywords::MENACE)
          game.tick!
        end
      end
      let!(:first_blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }
      let!(:second_blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }

      before { attack_with(attacker) }

      it "rejects one blocker as a set, and declares nothing" do
        expect { p2.declare_blockers(first_blocker => attacker) }
          .to raise_error(Magic::InvalidAnswer, /has menace/)
        expect(current_turn.blocking?(first_blocker)).to be(false)
      end

      it "accepts two blockers on the one attacker" do
        p2.declare_blockers(first_blocker => attacker, second_blocker => attacker)

        expect(current_turn.blocking?(first_blocker)).to be(true)
        expect(current_turn.blocking?(second_blocker)).to be(true)
        expect { current_turn.combat_damage! }.not_to raise_error
      end

      it "keeps the question open after a rejected answer, so it can be asked again" do
        action = Magic::Actions::DeclareBlockers.new(game: game, player: p2)
        question = action.next_question

        expect { action.answer!(question, { first_blocker => attacker }) }.to raise_error(Magic::InvalidAnswer)
        expect(action.next_question.id).to eq(:blocks)

        action.answer!(action.next_question, { first_blocker => attacker, second_blocker => attacker })
        expect(action.next_question).to be_nil
      end
    end

    it "puts two blockers on one attacker" do
      attacker = ResolvePermanent("Colossal Dreadmaw", owner: p1)
      attack_with(attacker)
      first_blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      second_blocker = ResolvePermanent("Grizzly Bears", owner: p2)

      p2.declare_blockers(first_blocker => attacker, second_blocker => attacker)

      expect(current_turn.attacks.first.blockers).to eq([first_blocker, second_blocker])
    end

    context "with a creature that can block two attackers" do
      let(:first_attacker) { ResolvePermanent("Grizzly Bears", owner: p1) }
      let(:second_attacker) { ResolvePermanent("Grizzly Bears", owner: p1) }
      let(:blocker) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }

      before do
        attack_with(first_attacker, second_attacker)
        allow(blocker).to receive(:maximum_attackers_blocked).and_return(2)
      end

      it "offers it as able to take two attackers" do
        question = Magic::Actions::DeclareBlockers.new(game: game, player: p2).next_question

        expect(question.max_each).to eq(2)
      end

      it "blocks both" do
        p2.declare_blockers(blocker => [first_attacker, second_attacker])

        expect(current_turn.combat.attacks_blocked_by(blocker).map(&:attacker)).to eq([first_attacker, second_attacker])
      end

      it "rejects more attackers than it can block" do
        allow(blocker).to receive(:maximum_attackers_blocked).and_return(1)

        action = Magic::Actions::DeclareBlockers.new(game: game, player: p2)
        question = Magic::Questions::Assign.new(id: :blocks, options: [blocker], choices: [first_attacker, second_attacker], max_each: 2)

        expect { action.answer!(question, { blocker => [first_attacker, second_attacker] }) }
          .to raise_error(Magic::InvalidAnswer, /can't block that many attackers/)
      end
    end

    it "rejects a creature that can't block alone blocking alone" do
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      attack_with(attacker)
      blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      allow(blocker).to receive(:cant_block_alone?).and_return(true)

      expect { p2.declare_blockers(blocker => attacker) }.to raise_error(Magic::InvalidAnswer, /can't block alone/)
    end

    it "is offered by legal_actions until it has been made" do
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      attack_with(attacker)
      ResolvePermanent("Grizzly Bears", owner: p2)

      expect(game.legal_actions(p2).grep(Magic::Actions::DeclareBlockers).size).to eq(1)

      p2.declare_blockers({})

      expect(game.legal_actions(p2).grep(Magic::Actions::DeclareBlockers)).to be_empty
    end

    it "asks Agent#choose_blockers through Agent#answer" do
      agent = Magic::Agents::ScriptedAgent.new
      question = Magic::Questions::Assign.new(id: :blocks, options: [], choices: [])
      expect(agent).to receive(:choose_blockers).with(game, []).and_return({})

      Magic::Agent.instance_method(:answer).bind_call(agent, game, question)
    end
  end

  describe "the game runner re-asking a rejected answer" do
    it "asks the agent again after an illegal block, and takes the legal one" do
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      attacker.grant_keyword(Magic::Cards::Keywords::MENACE)
      game.tick!
      first_blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      second_blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      attack_with(attacker)

      agent = Magic::Agents::ScriptedAgent.new(answers: [
        { first_blocker => attacker },
        { first_blocker => attacker, second_blocker => attacker },
      ])
      action = Magic::Actions::DeclareBlockers.new(game: game, player: p2)

      Magic::GameRunner.new(game: game).send(:prepare!, action, agent)
      game.take_action(action)

      expect(current_turn.attacks.first.blockers).to eq([first_blocker, second_blocker])
    end

    it "raises once the agent has answered wrongly too many times" do
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      attacker.grant_keyword(Magic::Cards::Keywords::MENACE)
      game.tick!
      blocker = ResolvePermanent("Grizzly Bears", owner: p2)
      attack_with(attacker)

      agent = Magic::Agents::ScriptedAgent.new(answers: Array.new(3) { { blocker => attacker } })
      action = Magic::Actions::DeclareBlockers.new(game: game, player: p2)

      expect { Magic::GameRunner.new(game: game).send(:prepare!, action, agent) }
        .to raise_error(Magic::InvalidAnswer, /has menace/)
    end
  end

  describe Magic::Actions::AssignCombatDamage do
    let(:attacker) do
      ResolvePermanent("Colossal Dreadmaw", owner: p1).tap { |dreadmaw| expect(dreadmaw).to be_trample }
    end
    let!(:blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }

    before do
      attack_with(attacker)
      p2.declare_blockers(blocker => attacker)
    end

    it "is offered to the attacking player for a blocked trampler" do
      expect(game.legal_actions(p1).grep(Magic::Actions::AssignCombatDamage).map(&:attacker)).to eq([attacker])
    end

    it "asks a Distribute question over the blocker and the defending player, defaulting to lethal then trample" do
      question = Magic::Actions::AssignCombatDamage.new(game: game, player: p1, attacker: attacker).next_question

      expect(question).to be_a(Magic::Questions::Distribute)
      expect(question.options).to eq([blocker, p2])
      expect(question.total).to eq(6)
      expect(question.default).to eq(blocker => 2, p2 => 4)
    end

    it "deals damage as divided" do
      action = Magic::Actions::AssignCombatDamage.new(game: game, player: p1, attacker: attacker)
      action.answer!(action.next_question, { blocker => 3, p2 => 3 })
      game.take_action(action)

      expect { current_turn.combat_damage! }.to change { p2.life }.by(-3)
      expect(blocker.zone).to be_nil
    end

    it "rejects trampling over before the blocker has lethal damage" do
      action = Magic::Actions::AssignCombatDamage.new(game: game, player: p1, attacker: attacker)

      expect { action.answer!(action.next_question, { blocker => 1, p2 => 5 }) }
        .to raise_error(Magic::InvalidAnswer, /must be assigned lethal damage/)
      expect(current_turn.attacks.first.damage_assignment).to be_nil
    end

    it "is no longer offered once the division is chosen" do
      action = Magic::Actions::AssignCombatDamage.new(game: game, player: p1, attacker: attacker)
      action.answer!(action.next_question, action.next_question.default)
      game.take_action(action)

      expect(game.legal_actions(p1).grep(Magic::Actions::AssignCombatDamage)).to be_empty
    end

    it "is answered with the engine's default division by FirstLegalAgent" do
      question = Magic::Actions::AssignCombatDamage.new(game: game, player: p1, attacker: attacker).next_question

      expect(Magic::Agents::FirstLegalAgent.new.answer(game, question)).to eq(blocker => 2, p2 => 4)
    end
  end

  it "keeps the assigned question Marshal-safe" do
    attacker = ResolvePermanent("Grizzly Bears", owner: p1)
    attack_with(attacker)
    ResolvePermanent("Grizzly Bears", owner: p2)
    question = Magic::Actions::DeclareBlockers.new(game: game, player: p2).next_question

    expect(Marshal.load(Marshal.dump(question)).id).to eq(:blocks)
  end
end
